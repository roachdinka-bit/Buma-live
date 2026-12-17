import 'reflect-metadata';
import { Controller, Get, Post, Param, Headers, Body, Module, BadRequestException, ConflictException, UnauthorizedException, NotFoundException, ForbiddenException, ServiceUnavailableException, ParseUUIDPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { Pool } from 'pg';
import jwt from 'jsonwebtoken';
import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { AccessToken } from 'livekit-server-sdk';

const required = (name: string): string => {
  const value = process.env[name];
  if (!value) throw new Error('Missing environment variable: ' + name);
  return value;
};
const pool = new Pool({ connectionString: required('DATABASE_URL') });
const secret = required('JWT_SECRET');
if (secret.length < 32) throw new Error('JWT_SECRET must be at least 32 characters');
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
async function account(header?: string) {
  if (!header?.startsWith('Bearer ')) throw new UnauthorizedException();
  let subject: string | undefined;
  try {
    const payload = jwt.verify(header.slice(7), secret, {algorithms:['HS256'], issuer:'buma-api', audience:'buma-mobile'});
    if (typeof payload !== 'string') subject = payload.sub;
  } catch { throw new UnauthorizedException(); }
  if (!subject || !uuid.test(subject)) throw new UnauthorizedException();
  const result = await pool.query('SELECT id,role,approved FROM accounts WHERE id=$1',[subject]);
  if (!result.rows.length) throw new UnauthorizedException();
  return result.rows[0];
}

const derive=promisify(scrypt);
async function passwordHash(password:string) {
  const salt=randomBytes(16).toString('hex');
  return salt+':'+(await derive(password,salt,64) as Buffer).toString('hex');
}
async function validPassword(password:string,stored:string) {
  const [salt,digest]=stored.split(':');
  if (!salt || !/^[0-9a-f]{128}$/.test(digest || '')) return false;
  return timingSafeEqual(await derive(password,salt,64) as Buffer,Buffer.from(digest,'hex'));
}
function credentials(body:unknown) {
  const b=body as Record<string,unknown> | null;
  if (!b || typeof b.email!=='string' || typeof b.password!=='string') throw new BadRequestException('Email and password required');
  const email=b.email.trim().toLowerCase();
  if (email.length>254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || b.password.length<12 || b.password.length>128) throw new BadRequestException('Invalid email or password length');
  return {email,password:b.password};
}
function session(id:string) {
  return {accessToken:jwt.sign({},secret,{algorithm:'HS256',subject:id,issuer:'buma-api',audience:'buma-mobile',expiresIn:'1h'})};
}
async function seller(header?:string) {
  const user=await account(header);
  if(user.role!=='seller' || !user.approved) throw new ForbiddenException('Seller approval required');
  return user;
}
function nameField(value:unknown) {
  if(typeof value!=='string' || !value.trim() || value.trim().length>200) throw new BadRequestException('Invalid name or title');
  return value.trim();
}

@Controller()
class ApiController {

  @Post('auth/register') async register(@Body() body:unknown) {
    const {email,password}=credentials(body);
    const hash=await passwordHash(password);
    const result=await pool.query("INSERT INTO accounts(email,password_hash) VALUES($1,$2) ON CONFLICT(email) DO NOTHING RETURNING id",[email,hash]);
    if(!result.rows.length) throw new ConflictException('Account already exists');
    return session(result.rows[0].id);
  }
  @Post('auth/login') async login(@Body() body:unknown) {
    const {email,password}=credentials(body);
    const result=await pool.query('SELECT id,password_hash FROM accounts WHERE email=$1',[email]);
    const user=result.rows[0];
    const valid=await validPassword(password,user?.password_hash || '00000000000000000000000000000000:'+ '0'.repeat(128));
    if(!user || !valid) throw new UnauthorizedException('Invalid credentials');
    return session(user.id);
  }
  @Get('me') async me(@Headers('authorization') header?:string) {return account(header);}
  @Post('seller/products') async createProduct(@Body() body:Record<string,unknown>,@Headers('authorization') header?:string) {
    const user=await seller(header);
    if(!body) throw new BadRequestException();
    const name=nameField(body.name),price=body.price_mnt,stock=body.stock;
    if(typeof price!=='number' || !Number.isInteger(price) || price<1 || price>2147483647 || typeof stock!=='number' || !Number.isInteger(stock) || stock<0 || stock>2147483647) throw new BadRequestException('Invalid price or stock');
    const result=await pool.query('INSERT INTO products(seller_id,name,price_mnt,stock,active) VALUES($1,$2,$3,$4,true) RETURNING id,name,price_mnt,stock',[user.id,name,price,stock]);
    return result.rows[0];
  }
  @Post('seller/live') async createRoom(@Body() body:Record<string,unknown>,@Headers('authorization') header?:string) {
    const user=await seller(header);
    const title=nameField(body?.title);
    const result=await pool.query("INSERT INTO live_rooms(seller_id,title,status) VALUES($1,$2,'live') RETURNING id,title,status",[user.id,title]);
    return result.rows[0];
  }
  @Post('seller/live/:id/pin/:productId') async pin(@Param('id',new ParseUUIDPipe()) id:string,@Param('productId',new ParseUUIDPipe()) productId:string,@Headers('authorization') header?:string) {
    const user=await seller(header);
    const result=await pool.query("UPDATE live_rooms r SET pinned_product_id=$1 WHERE r.id=$2 AND r.seller_id=$3 AND r.status='live' AND EXISTS(SELECT 1 FROM products p WHERE p.id=$1 AND p.seller_id=$3 AND p.active AND p.stock>0) RETURNING r.id,r.pinned_product_id",[productId,id,user.id]);
    if(!result.rows.length) throw new NotFoundException();
    return result.rows[0];
  }

  @Get('health') async health() { await pool.query('SELECT 1'); return {status:'ok'}; }
  @Get('products') async products() {
    const result=await pool.query("SELECT p.id,p.name,p.price_mnt,p.stock FROM products p JOIN accounts a ON a.id=p.seller_id WHERE p.active AND p.stock>0 AND a.role='seller' AND a.approved ORDER BY p.id LIMIT 100");
    return result.rows;
  }
  @Get('live') async live() {
    const result=await pool.query("SELECT r.id,r.title,r.pinned_product_id FROM live_rooms r JOIN accounts a ON a.id=r.seller_id WHERE r.status='live' AND a.role='seller' AND a.approved ORDER BY r.id LIMIT 100");
    return result.rows;
  }
  @Post('live/:id/token') async token(@Param('id',new ParseUUIDPipe()) id:string,@Headers('authorization') header?:string) {
    const user=await account(header);
    const result=await pool.query("SELECT r.* FROM live_rooms r JOIN accounts a ON a.id=r.seller_id WHERE r.id=$1 AND r.status='live' AND a.role='seller' AND a.approved",[id]);
    const room=result.rows[0];
    if (!room) throw new NotFoundException();
    const host=user.id===room.seller_id && user.role==='seller' && user.approved;
    if (user.id===room.seller_id && !host) throw new ForbiddenException();
    if (!process.env.LIVEKIT_URL || !process.env.LIVEKIT_API_KEY || !process.env.LIVEKIT_API_SECRET) throw new ServiceUnavailableException('Streaming is not configured');
    const token=new AccessToken(process.env.LIVEKIT_API_KEY,process.env.LIVEKIT_API_SECRET,{identity:user.id,ttl:'10m'});
    token.addGrant({room:id,roomJoin:true,canPublish:host,canSubscribe:true,canPublishData:false,canUpdateOwnMetadata:false});
    return {url:process.env.LIVEKIT_URL,token:await token.toJwt(),host};
  }
}
@Module({controllers:[ApiController]})
class AppModule {}
async function bootstrap() {
  const app=await NestFactory.create(AppModule);
  await app.listen(Number(process.env.PORT || 4000),'0.0.0.0');
}
bootstrap().catch(error=>{console.error(error.message);process.exit(1);});
