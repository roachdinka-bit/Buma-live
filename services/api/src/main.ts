import 'reflect-metadata';
import { Controller, Get, Post, Param, Headers, Module, UnauthorizedException, NotFoundException, ForbiddenException, ServiceUnavailableException, ParseUUIDPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { Pool } from 'pg';
import jwt from 'jsonwebtoken';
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
@Controller()
class ApiController {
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
