import { readFile, readdir } from 'node:fs/promises';
import { createHash, randomBytes, scrypt as scryptCallback } from 'node:crypto';
import { promisify } from 'node:util';
import pg from 'pg';
const scrypt=promisify(scryptCallback);
const pool=new pg.Pool({connectionString:process.env.DATABASE_URL});
let client;
try {
  if(!process.env.DATABASE_URL) throw new Error('DATABASE_URL is required');
  client=await pool.connect();
  await client.query('BEGIN');
  await client.query("SELECT pg_advisory_xact_lock(712048123)");
  await client.query('CREATE TABLE IF NOT EXISTS buma_migrations (name text PRIMARY KEY, checksum text NOT NULL, applied_at timestamptz NOT NULL DEFAULT now())');
  const dir=new URL('../../../database/',import.meta.url);
  for(const name of (await readdir(dir)).filter(n=>/^\d+_.+\.sql$/.test(n)).sort()){
    const raw=await readFile(new URL(name,dir),'utf8');
    const checksum=createHash('sha256').update(raw).digest('hex');
    const previous=(await client.query('SELECT checksum FROM buma_migrations WHERE name=$1',[name])).rows[0];
    if(previous){if(previous.checksum!==checksum)throw new Error('Migration checksum changed: '+name);continue;}
    const sql=raw.trim();
    if(!/^BEGIN;[\s\S]*COMMIT;$/i.test(sql))throw new Error('Expected transactional migration: '+name);
    await client.query(sql.replace(/^BEGIN;\s*/i,'').replace(/\s*COMMIT;$/i,''));
    await client.query('INSERT INTO buma_migrations(name,checksum) VALUES($1,$2)',[name,checksum]);
  }
  const email=process.env.BUMA_ADMIN_EMAIL?.trim().toLowerCase();
  const password=process.env.BUMA_ADMIN_PASSWORD;
  if(email||password){
    if(!email||!password||password.length<16||password.length>128||email.length>254||!/^\S+@\S+\.\S+$/.test(email))throw new Error('Invalid initial admin configuration');
    const existing=(await client.query('SELECT role FROM accounts WHERE email=$1',[email])).rows[0];
    if(existing && existing.role!=='admin')throw new Error('Initial admin email already belongs to a non-admin account');
    if(!existing){
      const salt=randomBytes(16).toString('hex');
      const hash=salt+':'+Buffer.from(await scrypt(password,salt,64)).toString('hex');
      await client.query("INSERT INTO accounts(email,password_hash,role,approved) VALUES($1,$2,'admin',true)",[email,hash]);
    }
  }
  await client.query('COMMIT');
  console.log('Database migrations complete');
} catch(error){
  if(client)await client.query('ROLLBACK').catch(()=>{});
  console.error('Database initialization failed:',error.code||error.message);
  process.exitCode=1;
} finally {client?.release();await pool.end();}
