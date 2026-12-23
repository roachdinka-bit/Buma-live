import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import pg from 'pg';
const pool=new pg.Pool({connectionString:process.env.DATABASE_URL});
const base=process.env.BUMA_TEST_URL || 'http://localhost:4000';
async function api(path,{token,body,status=200}={}) {
 const res=await fetch(base+path,{method:body===undefined?'GET':'POST',headers:{'content-type':'application/json',...(token?{authorization:'Bearer '+token}:{})},body:body===undefined?undefined:JSON.stringify(body)});
 const data=await res.json();
 assert.equal(res.status,status,JSON.stringify(data));
 return data;
}
async function register(){
 const email=randomUUID()+'@example.test';
 const {accessToken}=await api('/auth/register',{body:{email,password:randomUUID()},status:201});
 return {token:accessToken,email};
}
try {
 await api('/health');
 const buyer=await register(), seller=await register(), admin=await register(), other=await register();
 await pool.query("UPDATE accounts SET role='admin' WHERE email=$1",[admin.email]);
 const sellerId=(await api('/me',{token:seller.token})).id;
 await api('/admin/sellers/'+sellerId+'/approve',{token:buyer.token,body:{},status:403});
 await api('/admin/sellers/'+sellerId+'/approve',{token:admin.token,body:{},status:201});
 const pdd='https://mobile.yangkeduo.com/goods.html?goods_id=123456';
 const inputProduct={name:'Test product',price_mnt:12000,stock:2};
 const product=await api('/seller/products',{token:seller.token,body:{...inputProduct,supplier_link:'拼多多 '+pdd+' 打开查看'},status:201});
 assert.equal(product.supplier_provider,'pinduoduo');
 assert.equal(product.supplier_url,pdd);
 for(const [provider,link] of [['1688','https://detail.1688.com/offer/123456.html'],['taobao','https://item.taobao.com/item.htm?id=123456']]){
   const item=await api('/seller/products',{token:seller.token,body:{...inputProduct,supplier_link:link},status:201});
   assert.equal(item.supplier_provider,provider);
 }
 const noSource=await api('/seller/products',{token:seller.token,body:inputProduct,status:201});
 assert.equal(noSource.supplier_provider,null);
 await api('/seller/products',{token:seller.token,body:{...inputProduct,supplier_link:'https://example.test/item'},status:400});
 await api('/seller/products',{token:buyer.token,status:403});
 assert.equal((await api('/seller/products',{token:seller.token})).find(p=>p.id===product.id).supplier_url,pdd);
 const publicProduct=(await api('/products')).find(p=>p.id===product.id);
 assert.ok(publicProduct);
 assert.ok(!('supplier_url' in publicProduct) && !('supplier_provider' in publicProduct));
 const secondSeller=await register();
 const secondSellerId=(await api('/me',{token:secondSeller.token})).id;
 await api('/admin/sellers/'+secondSellerId+'/approve',{token:admin.token,body:{},status:201});
 const secondLink='https://item.taobao.com/item.htm?id=654321';
 const secondProduct=await api('/seller/products',{token:secondSeller.token,body:{...inputProduct,supplier_link:secondLink},status:201});
 const secondCatalog=await api('/seller/products',{token:secondSeller.token});
 assert.equal(secondCatalog.find(p=>p.id===secondProduct.id).supplier_url,secondLink);
 assert.ok(!secondCatalog.some(p=>p.id===product.id));
 assert.ok(!(await api('/seller/products',{token:seller.token})).some(p=>p.id===secondProduct.id));
 const room=await api('/seller/live',{token:seller.token,body:{title:'Test room'},status:201});
 await api('/seller/live/'+room.id+'/pin/'+product.id,{token:seller.token,body:{},status:201});
 const pinned=await api('/live/'+room.id);
 assert.equal(pinned.product_id,product.id);
 assert.ok(!('supplier_url' in pinned) && !('supplier_provider' in pinned));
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
 await api('/live/'+room.id+'/end',{token:seller.token,body:{},status:201});
 await api('/live/'+room.id,{status:404});
 console.log('BUMA API integration checks passed');
} finally {await pool.end();}
