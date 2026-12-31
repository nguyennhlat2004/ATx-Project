const APP_ORIGINS = new Set(['https://index-beb.pages.dev']);
const endpoint = '/api/soundcloud/likes';

function cors(request) {
  const origin=request.headers.get('Origin')||'';
  const headers={'Vary':'Origin','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'};
  if(APP_ORIGINS.has(origin)) headers['Access-Control-Allow-Origin']=origin;
  return headers;
}
function response(request,status,data){return new Response(JSON.stringify(data),{status,headers:{...cors(request),'Content-Type':'application/json; charset=utf-8'}});}
function normalizeProfile(value){
  let u;try{u=new URL(String(value||'').trim());}catch{return null;}
  if(u.protocol!=='https:'||!['soundcloud.com','www.soundcloud.com','m.soundcloud.com'].includes(u.hostname.toLowerCase())||u.username||u.password||u.port)return null;
  const parts=u.pathname.split('/').filter(Boolean);
  if(parts.length<1||parts.length>2||(parts.length===2&&parts[1].toLowerCase()!=='likes')||!/^[A-Za-z0-9_-]{1,100}$/.test(parts[0]))return null;
  return `https://soundcloud.com/${parts[0]}/likes`;
}
function decodeText(value){
  const names={amp:'&',lt:'<',gt:'>',quot:'"',apos:"'",nbsp:' '};
  return String(value||'').replace(/<[^>]*>/g,'').replace(/&(#x[0-9a-f]+|#\d+|amp|lt|gt|quot|apos|nbsp);/gi,(all,key)=>{
    if(key[0]==='#'){const code=key[1]?.toLowerCase()==='x'?parseInt(key.slice(2),16):parseInt(key.slice(1),10);return code>0&&code<=0x10ffff?String.fromCodePoint(code):'';}
    return names[key.toLowerCase()]||all;
  }).trim();
}
function parsePublicLikes(html, profile){
  const noscript=[...html.matchAll(/<noscript\b[^>]*>([\s\S]*?)<\/noscript>/gi)].map(x=>x[1]).find(x=>/Tracks and playlists liked by/i.test(x))||'';
  const result=[];const seen=new Set();
  for(const match of noscript.matchAll(/<article\b[^>]*>\s*<h2\b[^>]*>\s*<a\b([^>]*)>([\s\S]*?)<\/a>([\s\S]*?)<\/h2>/gi)){
    const href=match[1].match(/\bhref\s*=\s*["']([^"']+)["']/i)?.[1];if(!href)continue;
    let url;try{url=new URL(decodeText(href),'https://soundcloud.com');}catch{continue;}
    if(url.origin!=='https://soundcloud.com'||!/^\/[A-Za-z0-9_-]+\/[A-Za-z0-9_-]+\/?$/.test(url.pathname)||seen.has(url.href))continue;
    seen.add(url.href);const author=match[3].match(/<a\b[^>]*>([\s\S]*?)<\/a>/i)?.[1]||'';
    result.push({title:decodeText(match[2]).slice(0,300),artist:decodeText(author).slice(0,200),url:url.href,artwork:null});
  }
  let total=null;
  const hydration=html.match(/window\.__sc_hydration\s*=\s*(\[[\s\S]*?\])\s*;?\s*<\/script>/i)?.[1];
  if(hydration)try{const data=JSON.parse(hydration),u=data.find(x=>x?.hydratable==='user')?.data;const count=Number(u?.likes_count);if(Number.isSafeInteger(count)&&count>=0)total=count;}catch{}
  return {profile,total,tracks:result};
}
async function withTimeout(url,opts={},ms=12000){const ctrl=new AbortController(),timer=setTimeout(()=>ctrl.abort(),ms);try{return await fetch(url,{...opts,signal:ctrl.signal,redirect:'follow'});}finally{clearTimeout(timer);}}
async function artwork(track){
  const u=new URL('https://soundcloud.com/oembed');u.searchParams.set('url',track.url);u.searchParams.set('format','json');
  try{const r=await withTimeout(u.href,{},7000);if(!r.ok)return track;const item=await r.json(),img=new URL(item.thumbnail_url||'');if(img.protocol==='https:'&&(img.hostname==='sndcdn.com'||img.hostname.endsWith('.sndcdn.com')))track.artwork=img.href;}catch{}
  return track;
}
export default {
  async fetch(request){
    const url=new URL(request.url);
    if(url.pathname!==endpoint)return response(request,404,{error:'Không tìm thấy đường dẫn.'});
    if(request.method==='OPTIONS')return new Response(null,{status:204,headers:{...cors(request),'Access-Control-Allow-Methods':'POST, OPTIONS','Access-Control-Allow-Headers':'Content-Type','Access-Control-Max-Age':'600'}});
    if(request.method!=='POST')return response(request,405,{error:'Chỉ hỗ trợ POST.'});
    if(Number(request.headers.get('Content-Length')||0)>4096)return response(request,413,{error:'Dữ liệu quá dài.'});
    let body;try{body=await request.json();}catch{return response(request,400,{error:'Dữ liệu không hợp lệ.'});}
    const profile=normalizeProfile(body?.url);if(!profile)return response(request,400,{error:'Hãy nhập link trang cá nhân SoundCloud hoặc /likes công khai.'});
    try{
      const upstream=await withTimeout(profile,{headers:{'Accept':'text/html','User-Agent':'Mozilla/5.0 (compatible; LikesPreview/1.0)'}});
      if(!upstream.ok)return response(request,502,{error:`SoundCloud trả lỗi ${upstream.status}.`});
      const type=upstream.headers.get('content-type')||'';if(!type.includes('text/html'))return response(request,502,{error:'SoundCloud không trả về trang HTML.'});
      const html=await upstream.text();if(html.length>2_000_000)return response(request,502,{error:'Trang SoundCloud quá lớn.'});
      const data=parsePublicLikes(html,profile);await Promise.all(data.tracks.map(artwork));
      return response(request,200,{...data,complete:data.total!==null&&data.tracks.length>=data.total,notice:'Danh sách lấy từ HTML công khai, có thể không đầy đủ. Muốn tải cần dùng nguồn được người đăng cho phép.'});
    }catch(e){return response(request,502,{error:e?.name==='AbortError'?'SoundCloud phản hồi quá lâu.':'Không thể đọc trang SoundCloud.'});}
  }
};
