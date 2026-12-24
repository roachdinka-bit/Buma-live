import {checkStream} from './streaming.mjs';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import pg from 'pg';
const pool=new pg.Pool({connectionString:process.env.DATABASE_URL});
const base=process.env.BUMA_TEST_URL || 'http://localhost:4000';
async function api(path,{token,body,status=200}={}) {
 const res=await fetch(base+path,{method:body===undefined?'GET':'POST',headers:{'content-type':'application/json',...(token?{authorization:'Bearer '+token}:{})},body:body===undefined?undefined:JSON.stringify(body)});
 const data=await res.json();
 assert.equal(res.status,status,path);
 return data;
}
async function register(){
 const email=randomUUID()+'@example.test';
 const {accessToken}=await api('/auth/register',{body:{email,password:randomUUID()},status:201});
 return {token:accessToken,email};
}
try {
 await api('/health');
 const buyer=await register(), seller=await register(), other=await register();
 const {accessToken}=await api('/auth/login',{body:{
   email:process.env.BUMA_ADMIN_EMAIL,password:process.env.BUMA_ADMIN_PASSWORD
 },status:201});
 const admin={token:accessToken};
 assert.equal((await api('/me',{token:admin.token})).role,'admin');
 const sellerId=(await api('/me',{token:seller.token})).id;
 await api('/admin/sellers/'+sellerId+'/approve',{token:buyer.token,body:{},status:403});
 await api('/admin/sellers/'+sellerId+'/approve',{token:admin.token,body:{},status:201});
 const product=await api('/seller/products',{token:seller.token,body:{name:'Test product',price_mnt:12000,stock:2},status:201});
 await api('/seller/live',{token:buyer.token,body:{title:'Forbidden'},status:403});
 const room=await api('/seller/live',{token:seller.token,body:{title:'Test room'},status:201});
 await api('/seller/live/'+room.id+'/pin/'+product.id,{token:seller.token,body:{},status:201});
 assert.equal((await api('/live/'+room.id)).product_id,product.id);
 const key=randomUUID(), items=[{product_id:product.id,quantity:2}];
 const input={idempotency_key:key,items};
 const orders=await Promise.all([api('/orders',{token:buyer.token,body:input,status:201}),api('/orders',{token:buyer.token,body:input,status:201})]);
 assert.equal(orders[0].id,orders[1].id);
 assert.equal(String(orders[0].total_mnt),'24000');
 assert.equal(orders[0].status,'pending_payment');
 await api('/orders',{token:buyer.token,body:{idempotency_key:key,items:[{product_id:product.id,quantity:1}]},status:409});
 await api('/orders',{token:other.token,body:{idempotency_key:randomUUID(),items},status:409});
 await api('/orders/'+orders[0].id+'/cancel',{token:other.token,body:{},status:404});
 await Promise.all([api('/orders/'+orders[0].id+'/cancel',{token:buyer.token,body:{},status:201}),api('/orders/'+orders[0].id+'/cancel',{token:buyer.token,body:{},status:201})]);
 assert.equal((await pool.query('SELECT stock FROM products WHERE id=$1',[product.id])).rows[0].stock,2);
 const chat=await api('/live/'+room.id+'/chat',{token:buyer.token,body:{message:'Hello BUMA'},status:201});
 assert.equal((await api('/live/'+room.id+'/chat',{token:buyer.token}))[0].body,'Hello BUMA');
 await api('/live/'+room.id+'/chat',{token:buyer.token,body:{message:'Spam'},status:429});
 await api('/admin/live/'+room.id+'/chat/'+chat.id+'/hide',{token:buyer.token,body:{},status:403});
 await api('/admin/live/'+room.id+'/chat/'+chat.id+'/hide',{token:admin.token,body:{},status:201});
 assert.equal((await api('/live/'+room.id+'/chat',{token:buyer.token})).length,0);
 await api('/live/'+room.id+'/end',{token:other.token,body:{},status:404});
 await checkStream(api,room.id,seller,buyer,admin);
 await api('/live/'+room.id+'/end',{token:seller.token,body:{},status:201});
 await api('/live/'+room.id,{status:404});
 console.log('BUMA API integration checks passed');
} finally {await pool.end();}
