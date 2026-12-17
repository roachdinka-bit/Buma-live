// Sandbox transport only. Not connected to order mutation routes.
const BASE='https://merchant-sandbox.qpay.mn';
export interface QPayConfig { clientId:string; clientSecret:string; invoiceCode:string; receiverCode:string; callbackUrl:string; }
type Json=Record<string,unknown>;
export class QPaySandbox {
  private token?:string;
  private tokenUntil=0;
  constructor(private readonly config:QPayConfig,private readonly transport:typeof fetch=fetch) {
    if(!config.clientId||!config.clientSecret||!config.invoiceCode||!config.receiverCode) throw new Error('Missing QPay sandbox configuration');
    const callback=new URL(config.callbackUrl);
    if(callback.protocol!=='https:'||callback.username||callback.password) throw new Error('HTTPS callback required');
  }
  private async post(path:string,authorization:string,body?:Json):Promise<Json> {
    const response=await this.transport(BASE+path,{method:'POST',headers:{authorization,'content-type':'application/json'},body:body?JSON.stringify(body):undefined,signal:AbortSignal.timeout(15000),redirect:'error'});
    if(!response.ok) throw new Error('QPay sandbox HTTP '+response.status);
    const data:unknown=await response.json();
    if(!data||typeof data!=='object'||Array.isArray(data)) throw new Error('Invalid QPay response');
    return data as Json;
  }
  private async access():Promise<string> {
    if(this.token&&Date.now()<this.tokenUntil)return this.token;
    const result=await this.post('/v2/auth/token','Basic '+Buffer.from(this.config.clientId+':'+this.config.clientSecret).toString('base64'));
    if(typeof result.access_token!=='string'||!result.access_token) throw new Error('Missing QPay access token');
    this.token=result.access_token;
    const expiry=Number(result.expires_in);
    const now=Date.now();
    // Cache conservatively only when an absolute expiry is provided.
    this.tokenUntil=Number.isFinite(expiry)&&expiry*1000>now?Math.min(expiry*1000-30000,now+300000):0;
    return this.token;
  }
  async createInvoice(orderId:string,amountMnt:number):Promise<Json> {
    if(!/^[a-f0-9-]{36}$/i.test(orderId)||!Number.isSafeInteger(amountMnt)||amountMnt<=0)throw new Error('Invalid invoice input');
    const result=await this.post('/v2/invoice','Bearer '+await this.access(),{
      invoice_code:this.config.invoiceCode,sender_invoice_no:orderId,invoice_receiver_code:this.config.receiverCode,
      invoice_description:'BUMA sandbox order '+orderId,amount:amountMnt,callback_url:this.config.callbackUrl
    });
    if(typeof result.invoice_id!=='string'||!result.invoice_id)throw new Error('Missing invoice ID; reconcile before retrying');
    return result;
  }
  async checkInvoice(invoiceId:string):Promise<Json> {
    if(!invoiceId)throw new Error('Missing invoice ID');
    return this.post('/v2/payment/check','Bearer '+await this.access(),{object_type:'INVOICE',object_id:invoiceId,offset:{page_number:1,page_limit:100}});
  }
}
