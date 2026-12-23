// Makes the PDF manual. Run: node docs/manual/build.js <folder with the pictures> <out.pdf>
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const [shots, out] = process.argv.slice(2).map((p) => path.resolve(p));
const font = (w, f) => `@font-face{font-family:Onest;font-weight:${w};src:url(data:font/ttf;base64,${fs.readFileSync(path.join(__dirname, '../../assets/fonts/Onest_' + f + '.ttf')).toString('base64')})}`;
const img = (n) => `<img src="data:image/png;base64,${fs.readFileSync(path.join(shots, n + '.png')).toString('base64')}">`;
const li = (tag, a) => `<${tag}>${a.map((x) => `<li>${x}</li>`).join('')}</${tag}>`;
const table = (rows, head) => `<table>${head ? `<tr>${head.map((h) => `<th>${h}</th>`).join('')}</tr>` : ''}${rows.map((r) => `<tr>${r.map((c) => `<td>${c}</td>`).join('')}</tr>`).join('')}</table>`;
const mods = [];
/** One module: what it is, what is on the screen, how to do each job, what the app does by itself. */
function mod(id, name, who, about, pics, { has, how, auto, care, demo }) {
  mods.push([id, name, who]);
  return `<section id="${id}"><header><h2>${name}</h2><span class="who">${who}</span></header><p class="lead">${about}</p>
  <div class="two"><div class="text">
  ${has ? `<h3>Screen par kya hai</h3>${table(has)}` : ''}
  ${how.map(([t, s]) => `<div class="job"><h3>${t}</h3>${li('ol', s)}</div>`).join('')}
  ${auto ? `<div class="box auto"><h3>App khud kya karti hai</h3>${li('ul', auto)}</div>` : ''}
  ${care ? `<div class="box care"><h3>Yaad rakhein</h3>${li('ul', care)}</div>` : ''}
  ${demo ? `<div class="box demo"><b>Prototype mein:</b> ${demo}</div>` : ''}
  </div><div class="pics n${pics.length}">${pics.map(([n, c]) => `<figure>${img(n)}<figcaption>${c}</figcaption></figure>`).join('')}</div></div></section>`;
}
const M = 'Sirf maalik', L = 'Maalik aur larka';
const body = [
mod('shuru', 'App kholna aur zubaan', L, 'App kholte hi pehli screen par zubaan chunein, phir batayein ke maalik hain ya larka.', [['login', 'Pehli screen']], {
  has: [['English, Roman Urdu, اردو', 'Poori app isi zubaan mein ho jati hai. Baad mein Settings se badal sakte hain.'], ['Maalik ban kar dekhein', 'Sab kuch nazar aata hai.'], ['Larka ban kar dekhein', 'Sirf bill, purane bill aur stock nazar aata hai.']],
  how: [['Screens ke beech jana', ['Mobile par neeche paanch button hain: <b>Aaj, Stock, Naya bill, Udhaar, Aur</b>.', 'Baqi sab module <b>Aur</b> mein hain.', 'Computer par sab module ek taraf ki patti mein nazar aate hain.']]],
  demo: 'shuru mein email, password ya PIN nahi mangta. Asli app mein har shakhs ka apna login aur device ka PIN hoga.' }),
mod('aaj', 'Aaj', M, 'Maalik ki pehli screen: aaj ka munafa, pichle 7 din, aur jo kaam aaj karne hain.', [['aaj', 'Aaj ki screen']], {
  has: [['Aaj ka munafa', 'Bechi hui dawaiyon ki qeemat, minus un ki khareed. Neeche kul sale aur bills ki ginti.'], ['7 din ke khane', 'Har khana ek din ki sale hai. Jitna ooncha, utni zyada sale.'], ['Aaj ke kaam', 'Qareeb aane wale check, kam stock ke order, expiry, udhaar aur summary. Dabane se wahi module khulta hai.'], ['Paise ka hisaab', 'Naqd, udhaar, udhaar wapas mila, munafa, dukaan ka kharcha aur bachat.']],
  how: [['Kisi pichle din ka hisaab dekhna', ['Upar us din ke khane ko dabayein.', 'Munafa aur neeche ka hisaab usi din ka ho jayega.', 'Wapas aane ke liye <b>Aaj</b> wala khana dabayein.']]],
  auto: ['Din raat 2 baje se agli raat 2 baje tak ginta hai, taake der raat ki sale usi din mein aaye.', 'Clearing mein 4 din se kam reh jayein to check yahan aa jata hai.', 'Kahin stock minus mein chala jaye to <b>Stock dekh lein</b> ka laal nishan aata hai.'] }),
mod('bill', 'Naya bill', L, 'Customer ka bill banana. Bill save hote hi stock khud kam ho jata hai, net ho ya na ho.', [['bill-tadaad', 'Tadaad likhna'], ['bill', 'Bill tayyar']], {
  how: [['Naqd bill banana', ['Upar khane mein dawa ya company ka naam likhein.', 'Dawa par dabayein.', '<b>Dabba</b> ya <b>goli</b> mein tadaad likhein, phir <b>Theek hai</b>. Dono saath bhi likh sakte hain, jaise 2 dabba aur 5 goli.', 'Aur dawaiyan bhi isi tarah daalein.', '<b>Bill save</b> dabayein. Bill number aur raqam samne aa jayegi.']], ['Udhaar par bill banana', ['Dawaiyan daalne ke baad <b>Udhaar</b> ka button on karein.', 'Customer ka naam likhein aur neeche aane wali list se chunein.', '<b>Bill save</b> dabayein. Raqam us ke khate mein likh di jati hai.']], ['Tadaad badalna ya dawa hatana', ['Bill mein dawa par dabane se tadaad badalti hai.', '✕ dabane se dawa bill se nikal jati hai.']]],
  auto: ['Khuli goli ki qeemat dabbe ki qeemat se khud nikalti hai.', 'Jis batch ki expiry pehle hai wo pehle bikta hai. Expire ho chuka maal bikta hi nahi.', 'Stock se zyada tadaad nahi likhi ja sakti.', 'Bill ke beech app band ho jaye to adhoora bill wahin milta hai. Stock save se pehle nahi chherta.'],
  care: ['Save hua bill mitaya ya badla nahi ja sakta. Ghalti ho to <b>Bills</b> mein ja kar wapsi karein.', 'Naya customer ka naam likhne se us ka khata khud ban jata hai.'] }),
mod('bills', 'Bills aur wapsi', L, 'Purane bill dhoondna, aur customer dawa wapas laye to wapsi karna.', [['bills', 'Purane bill'], ['wapsi', 'Wapsi']], {
  has: [['Hara nishan', 'Naqd bill'], ['Peela nishan', 'Udhaar ka bill, customer ke naam ke saath'], ['Har line', 'Bill number, waqt, kis ne banaya, aur raqam']],
  how: [['Wapsi karna', ['Bill number ya customer ka naam likh kar bill dhoondein aur kholein.', 'Jo dawa wapas aayi hai us ke samne <b>Wapsi</b> dabayein.', 'Kitni wapas aayi, wo likh kar <b>Theek hai</b> dabayein.', 'Dawa kharab ho to neeche wale khane par nishan lagayein.', '<b>Wapsi save</b> dabayein. App bata degi ke kitni raqam wapas karni hai.']]],
  auto: ['Theek dawa usi batch ke stock mein wapas jati hai. Kharab dawa alag khane mein jati hai aur dobara nahi bikti.', 'Naqd bill ho to app raqam wapas karne ko kehti hai. Udhaar ho to customer ka baqaya kam ho jata hai.', 'Bill se zyada wapsi nahi ho sakti.', 'Munafa bhi khud kam ho jata hai.'] }),
mod('stock', 'Stock', 'Larka dekh sakta hai, badal sirf maalik sakta hai', 'Har dawa kitni bachi hai, kaunsi kam hai, aur kaunsi kharab ya expire ho chuki hai.', [['stock', 'Stock ki list'], ['nayi-dawa', 'Nayi dawa'], ['ginti', 'Asal ginti']], {
  has: [['Sab, Kam, Kharab, Expire', 'Upar ke button list ko chhaant dete hain. Saath mein ginti likhi hoti hai.'], ['Peela “Kam”', 'Stock aap ki likhi hui hadd tak aa gaya hai.'], ['Laal “Khatam”', 'Bechne ke liye kuch nahi bacha.']],
  how: [['Nayi dawa daalna', ['<b>Nayi dawa</b> dabayein.', 'Naam, company, aur sab se chhoti unit chunein (goli, bottle, tube waghera).', 'Ek dabbe mein kitni goliyan hain, aur poore dabbe ki bechne ki qeemat likhein.', 'Kitne se kam hone par alert chahiye, wo goliyon mein likhein.', '<b>Save</b> dabayein. Stock abhi 0 hoga, maal <b>Maal aaya</b> se chadhega.']], ['Qeemat ya naam badalna', ['Dawa par dabayein, phir upar pencil ka nishan.', 'Badal kar <b>Save</b>. Purane bill waise hi rehte hain.']], ['Haath ki ginti se stock theek karna', ['Dawa par dabayein. Us ke saare batch nazar aayenge.', 'Batch ke samne <b>Ginti</b> dabayein.', 'Asal tadaad goliyon mein aur wajah likh kar <b>Save</b>.']]],
  auto: ['Stock ka number koi seedha nahi likhta. Har bill, maal, wapsi aur ginti alag entry hai, aur stock un ka jor hai.', 'Ginti pehle ke sab se bare maal se teen guna se zyada ho to app save karne se pehle dobara poochti hai.'] }),
mod('tasveer', 'Bill ki tasveer', M, 'Distributor ke bill ki tasveer se maal chadhana. 0.5% tax ka hisaab khud hota hai.', [['tasveer', 'Bill chunna'], ['tasveer-jaanch', 'Jaanch karna']], {
  how: [['Bill chadhana', ['List se bill chunein. App use parh kar har dawa, tadaad, batch, expiry aur raqam likh deti hai.', 'Har line kaghaz wale bill se milayein.', 'Peeli line ka matlab hai ke wo saaf nahi parhi gayi. Kaghaz se mila kar us par nishan lagayein.', '<b>Theek hai, stock mein daalein</b> dabayein. Tab hi stock barhta hai.']]],
  has: [['Tax line mein shamil', 'Jaise UDL. App kuch nahi jorti.'], ['Tax neeche alag likha', 'Jaise City Pharma. App ise har dawa par us ki raqam ke hisaab se baant deti hai.'], ['Kacha bill', 'Tax nahi likha hota. Ek button se har dawa par 0.5% lagta hai, chahein to band kar dein.']],
  auto: ['Jab tak shak wali line par nishan na lage, save ka button band rehta hai.', 'Tax khareed ki qeemat mein jata hai, is liye munafa sahi nikalta hai.'],
  demo: 'camera aur AI abhi nahi lagi. Teen namoona bill hain jin ki lines pehle se tayyar hain. Tax aur stock ka hisaab asli hai.' }),
mod('maal', 'Maal aaya', M, 'Distributor ka bill haath se likhna, aur shuru mein dukaan ka poora stock chadhana.', [['maal-line', 'Dawa ki line'], ['maal', 'Bill tayyar']], {
  has: [['Distributor bill', 'Roz ka aane wala maal'], ['Shuru ki ginti', 'Pehli dafa dukaan mein rakha hua stock. Is mein bill ki kul raqam nahi mangi jati.']],
  how: [['Bill likhna', ['Distributor ka naam aur bill number likhein.', '<b>Dawa daalein</b> dabayein aur dawa chunein. List mein na ho to upar <b>Nayi dawa</b>.', 'Dabbe, expiry ka mahina aur saal, batch number, aur us line ki kul khareed tax samet likhein.', 'Sari dawaiyan aise hi daalein.', 'Neeche bill par likhi kul raqam likhein.', '<b>Theek hai, stock mein daalein</b> dabayein.']]],
  auto: ['Lines ka jor bill ki kul raqam se na mile to app save nahi karti aur dono raqam dikhati hai.', 'Koi tadaad pehle ke sab se bare maal se teen guna se zyada ho to app poochti hai ke kya ye sahi hai.', 'Adhoora bill mehfooz rehta hai. App band ho jaye to baad mein wahin se likhein.'] }),
mod('order', 'Order', M, 'Jo dawaiyan kam ho gayi hain un ka order, har distributor ka alag, WhatsApp ke liye tayyar.', [['order', 'Order ki list']], {
  how: [['Order bhejna', ['Har dawa ke samne tadaad dekhein. <b>+</b> aur <b>−</b> se badlein.', 'Jo dawa nahi mangwani us ki tadaad 0 kar dein.', '<b>Order bhejein</b> dabayein. Poora message samne aa jayega.', '<b>WhatsApp par bhejein</b> dabayein, distributor chunein, aur WhatsApp mein Send dabayein.']]],
  auto: ['Dawa us distributor ke naam aati hai jis se us ka maal pichli dafa aaya tha.', 'App itni tadaad likhti hai ke stock aap ki hadd ka teen guna ho jaye.'],
  care: ['Jis dawa mein alert ki hadd 0 hai wo yahan nahi aati.', 'Order bhejne se stock nahi barhta. Maal aane par use <b>Maal aaya</b> ya <b>Bill ki tasveer</b> se chadhayein.'] }),
mod('expiry', 'Expiry', M, 'Agle 6 mahine mein expire hone wala maal, aur distributor ko bhejne ki list.', [['expiry', 'Expiry ki list']], {
  has: [['Upar ki raqam', 'Aise saare maal ki qeemat, khareed ke hisaab se'], ['Laal', 'Expire ho chuka, ya 1 mahine mein hoga'], ['Peela', '3 mahine mein'], ['Safed', '6 mahine mein']],
  how: [['Distributor ko list bhejna', ['Distributor ke naam wala button dabayein, jaise <b>UDL ko list</b>.', 'Message mein dawa, batch, expiry aur tadaad likhi hogi.', '<b>WhatsApp par bhejein</b> dabayein.']]],
  auto: ['Jo batch bik kar khatam ho jaye wo list se khud nikal jata hai.', 'Expire ho chuka maal bill mein nahi bikta.'],
  demo: 'list har waqt tazi rehti hai, lekin 6, 3 aur 1 mahine par phone ki notification abhi nahi aati.' }),
mod('checks', 'Checks', M, 'Distributor ko diye hue UBL check, un ki clearing ka din aur alert ka waqt.', [['checks', 'Baqi check'], ['naya-check', 'Naya check']], {
  how: [['Naya check likhna', ['<b>Naya check</b> dabayein.', 'Kis ko diya, raqam, check number aur check ki tareekh likhein.', '<b>Save</b> dabayein.']], ['Bank ki chutti daalna', ['<b>Bank ki chutti</b> dabayein.', 'Chutti ka naam (jaise Eid) aur tareekh likh kar <b>Save</b>.', 'Us din wale check khud aage chale jayenge.']], ['Check clear ho jaye', ['Us check par <b>Clear ho gaya</b> dabayein aur <b>Haan</b> karein. Wo list se nikal jayega.']]],
  auto: ['Hafta, Itwaar ya bank ki chutti ho to clearing agle kaam ke din par chali jati hai.', 'Do alert ka waqt nikalta hai: clearing se pehle wale kaam ke din 11 baje, jab bank khula ho, aur clearing ki raat 12 baje.'],
  care: ['Eid jaisi chuttiyan khud daalni hoti hain.'],
  demo: 'alert ka waqt screen par likha hai, phone par abhi nahi bajta. <b>Message</b> se yaad-dihani WhatsApp par bhej sakte hain.' }),
mod('udhaar', 'Udhaar', M, 'Har customer ka khata, aur mahine ki 1 tareekh ke message.', [['udhaar', 'Sab customer'], ['customer', 'Ek khata'], ['message', 'Tayyar message']], {
  how: [['Customer paise de jaye', ['Customer par dabayein, phir <b>Raqam mili</b>.', 'Kitne diye, wo likh kar <b>Save</b>. Baqaya foran kam ho jayega.']], ['Naya customer daalna', ['<b>Naya</b> dabayein, naam aur WhatsApp number likhein, phir <b>Save</b>.']], ['Mahine ke message bhejna', ['<b>Mahine ke message</b> dabayein. Jin par baqaya hai un ki list aayegi.', 'Ek ek customer par dabayein aur WhatsApp se bhejein.', 'Jis ka message khul gaya us par hara nishan aa jata hai.']]],
  auto: ['Udhaar ka bill aur wapsi khate mein khud likhi jati hai.', 'Message mein pichla baqaya, is mahine ki dawai, diye hue paise aur kul baqaya hota hai.', 'Khate mein bill par dabane se poora bill khulta hai.'],
  care: ['Khata naam se chalta hai. Ek hi naam ke do customer hon to farq likhein, jaise “Aslam Tailor” aur “Aslam Kiryana”.', 'Number na likha ho to WhatsApp mein customer khud chunna parta hai.'] }),
mod('kharcha', 'Kharcha', M, 'Ghar, larke aur dukaan ka kharcha, teeno alag.', [['kharcha', 'Ghar ka kharcha'], ['larke', 'Larkon ka hisaab']], {
  has: [['Ghar', 'Zaati kharcha. Dukaan ke munafe se nahi kat-ta.'], ['Larke', 'Har larke ki salary, is mahine liya hua advance, aur dene wali raqam.'], ['Dukaan', 'Bijli, chai waghera. Munafe se kat kar bachat banti hai.']],
  how: [['Kharcha likhna', ['Upar <b>Ghar</b> ya <b>Dukaan</b> chunein.', '<b>Kharcha likhein</b>, phir raqam aur kis cheez ka hai.', '<b>Save</b> dabayein.']], ['Larke ko advance dena', ['<b>Larke</b> mein us ke naam ke neeche <b>Advance</b> dabayein.', 'Raqam likh kar <b>Save</b>. “Dene hain” khud kam ho jata hai.']], ['Mahine ke aakhir mein salary', ['<b>Dene hain</b> wali raqam larke ko dein.', '<b>Salary de di</b> dabayein aur <b>Haan</b> karein.']], ['Naya larka ya salary badalna', ['Neeche <b>Naya larka ya salary badlein</b> dabayein.', 'Naam aur mahine ki salary likhein. Purana naam likhne se us ki salary badal jati hai.']]],
  care: ['Salary aur advance abhi roz ki <b>Bachat</b> mein se nahi kat-te. Bachat mein sirf Dukaan wala kharcha kat-ta hai.', 'Advance salary se zyada ho jaye to baqi raqam agle mahine mein khud nahi jati.'] }),
mod('summary', 'Raat ki summary', M, 'Poore din ka hisaab ek message mein.', [['summary', 'Din ka hisaab']], {
  has: [['Sale', 'Naqd aur udhaar, dono mila kar'], ['Udhaar wapas mila', 'Purane udhaar ke jo paise aaj aaye'], ['Munafa', 'Sale minus dawaiyon ki khareed'], ['Bachat', 'Munafa minus dukaan ka kharcha']],
  how: [['Summary dekhna ya bhejna', ['Upar <b>Aaj</b>, <b>Kal</b> ya <b>Parson</b> chunein.', '<b>Summary bhejein</b> dabayein, phir WhatsApp par bhejein.']]],
  auto: ['Message mein agle din clear hone wale check aur kam stock ki ginti bhi hoti hai.'],
  demo: 'summary har waqt dekh sakte hain, lekin raat 2 baje khud nahi aati.' }),
mod('net', 'Net band test', M, 'Ye dikhane ke liye hai ke net jane par stock kharab nahi hota. Ek hi screen par do device hain.', [['net-band', 'Mobile ka net band'], ['net-on', 'Net wapas on']], {
  how: [['Test karna', ['Dono par Panadol ka stock 100 hai. <b>Mobile</b> ka net band karein.', 'Mobile par <b>5 bechein</b>, computer par <b>3 bechein</b> dabayein.', 'Mobile 95 aur computer 97 dikhayega, kyunke abhi baat nahi hui.', 'Mobile ka net on karein. Dono par <b>92</b> ho jayega.']]],
  auto: ['Device “stock 95 hai” nahi bhejti, “5 bike” bhejti hai. Is liye 100 − 5 − 3 hamesha 92 aata hai.', 'Har bill ka apna ID hai, dobara pahunche to dobara nahi ginta.'],
  care: ['Ye test ka stock alag hai, dukaan ke stock par asar nahi parta.'],
  demo: 'bill, stock aur Sync ka code asli hai, server namoone ka hai. Do asli mobile ka Sync server lagne ke baad chalega.' }),
mod('settings', 'Settings', L, 'Upar kone mein gol nishan se khulti hai.', [['settings', 'Settings']], {
  how: [['Zubaan badalna', ['Teeno mein se ek zubaan dabayein. Poori app foran badal jati hai.', 'Har device ki apni zubaan hoti hai.']], ['Maalik se larka banna', ['<b>Maalik ya larka badlein</b> dabayein, phir pehli screen se chunein.']], ['Namoona dukaan saaf karna', ['<b>Namoona dukaan dobara shuru karein</b> dabayein aur <b>Haan</b> karein.', 'Aap ki daali hui entries mit jayengi aur namoona hisaab phir se ban jayega.']]],
  demo: '“dobara shuru” ka button sirf prototype mein hai. Asli dukaan ki app mein ye nahi hoga.' }),
];
const yes = '✓', no = '–';
const roles = table([['Naya bill, udhaar par bill', yes, yes], ['Purane bill aur wapsi', yes, yes], ['Stock dekhna', yes, yes], ['Dawa, qeemat ya ginti badalna', yes, no], ['Maal chadhana, khareed ki qeemat', yes, no], ['Munafa, bachat, summary', yes, no], ['Customer ka baqaya', yes, no], ['Checks, order, expiry', yes, no], ['Ghar, larke aur dukaan ka kharcha', yes, no]], ['Kaam', 'Maalik', 'Larka']);
const html = `<!doctype html><meta charset="utf-8"><title>Dukaan app: user manual</title><style>
${font(400, '400Regular')}${font(600, '600SemiBold')}${font(700, '700Bold')}
@page{size:A4;margin:15mm 15mm 17mm}*{box-sizing:border-box}
body{font:10.2pt/1.5 Onest,'Noto Naskh Arabic','DejaVu Sans',sans-serif;color:#14241D;margin:0;-webkit-print-color-adjust:exact}
h1{font-size:34pt;line-height:1.1;margin:0 0 10px}h2{font-size:21pt;line-height:1.15;margin:0}h3{font-size:11pt;margin:0 0 4px;color:#0B6B4B;break-after:avoid}
section{break-before:page}section>header{display:flex;justify-content:space-between;align-items:center;gap:16px;border-bottom:2px solid #0C3B2E;padding-bottom:8px}
.who{font-size:8.5pt;font-weight:600;background:#DDF0E6;color:#0C3B2E;border-radius:7px;padding:4px 9px;text-align:right}
.lead{font-size:11.5pt;color:#3d4d45;margin:10px 0 14px}.two{display:flex;gap:20px;align-items:flex-start}.text{flex:1}.pics{width:205px;display:flex;flex-direction:column;gap:10px}
.pics.n3{width:126px}figure{margin:0;break-inside:avoid}figure img{width:100%;display:block;border:1px solid #c9d3cb;border-radius:10px}figcaption{font-size:8.3pt;color:#56665D;text-align:center;margin-top:3px}
table{border-collapse:collapse;width:100%;margin:0 0 14px}td,th{border-bottom:1px solid #DDE4DD;padding:5px 8px 5px 0;vertical-align:top;text-align:left}tr{break-inside:avoid}td:first-child{font-weight:600;width:34%}
ol,ul{margin:0 0 12px;padding-left:19px}li{margin-bottom:3px}.job{break-inside:avoid}
.box{border-radius:10px;padding:10px 14px;margin-top:10px;break-inside:avoid}.box ul{margin:0}.auto{background:#EEF6F1}.care{background:#FDF1D3}.care h3{color:#7A4F00}.demo{border:1px solid #c9d3cb}
.cover{background:#0C3B2E;color:#fff;border-radius:18px;padding:34px 34px 30px;margin-bottom:22px}.cover p{color:#CFE3D8;font-size:12.5pt;margin:0;max-width:430px}
.toc{columns:2;column-gap:28px;margin-bottom:18px}.toc a{display:flex;justify-content:space-between;gap:8px;color:inherit;text-decoration:none;padding:6px 0;border-bottom:1px solid #DDE4DD;break-inside:avoid}.toc b{font-weight:600}.toc span{font-size:8.3pt;color:#56665D;text-align:right}
.roles td:not(:first-child),.roles th:not(:first-child){text-align:center;width:16%}.roles td:first-child{width:auto;font-weight:400}.wide{display:block;width:62%;border:1px solid #c9d3cb;border-radius:10px}
</style>
<div class="cover"><h1>Dukaan app</h1><p>User manual: har module mein kya hai, use kaise chalana hai, aur app khud kya karti hai. Prototype version 1.2.</p></div>
<h3>Module</h3><div class="toc">${mods.map(([i, n, w]) => `<a href="#${i}"><b>${n}</b><span>${w === M || w === L ? w : 'Maalik, larka sirf dekhe'}</span></a>`).join('')}<a href="#roz"><b>Roz ka kaam aur mushkilein</b><span></span></a></div>
<h3>Kaun kya kar sakta hai</h3><div class="roles">${roles}</div>
${body.join('')}
<section id="roz"><header><h2>Roz ka kaam aur mushkilein</h2></header>
<p class="lead">Kaunsa module kis waqt kaam aata hai, aur aam sawalon ke jawab.</p>
${table([['Din bhar', 'Larka <b>Naya bill</b> banata hai. Wapsi <b>Bills</b> se.'], ['Maal aane par', 'Maalik <b>Bill ki tasveer</b> ya <b>Maal aaya</b> se chadhata hai.'], ['Subah ya shaam', '<b>Aaj ke kaam</b> dekhein: check, order, expiry.'], ['Raat', '<b>Raat ki summary</b> dekhein.'], ['1 tareekh', '<b>Udhaar</b> mein <b>Mahine ke message</b>, aur <b>Expiry</b> ki list distributor ko.'], ['Mahine ke aakhir mein', '<b>Kharcha</b> mein <b>Larke</b>: advance kaat kar salary.']], ['Kab', 'Kya karein'])}
${table([['Net ya light chali gayi', 'Mobile par bill banate rahein. Bill device mein mehfooz rehte hain.'], ['Ghalat bill save ho gaya', 'Bills mein wo bill kholein, poori wapsi karein, phir sahi bill banayein.'], ['Dawa list mein halki nazar aa rahi hai', 'Us ka bechne wala stock khatam hai. Maal aaya ho to pehle use chadhayein.'], ['Lines ka jor bill se nahi milta', 'Kisi line ki raqam ghalat hai, ya tax shamil nahi kiya. Har line kaghaz se milayein.'], ['App ka stock asal se alag hai', 'Batch ki <b>Ginti</b> karein aur wajah likhein.'], ['WhatsApp nahi khula', '<b>Copy</b> dabayein aur message WhatsApp mein khud paste karein.']], ['Mushkil', 'Hal'])}
<h3 style="margin-top:8px">Computer par</h3><p style="margin:0 0 8px">Wahi app, bas sab module ek saath nazar aate hain aur bill dawaiyon ke barabar mein banta hai. Windows wali app abhi nahi bani.</p><img class="wide" src="${img('computer').match(/src="([^"]+)/)[1]}">
</section>`;
(async () => {
  const b = await chromium.launch(), p = await b.newPage();
  await p.setContent(html, { waitUntil: 'load' });
  await p.evaluate(() => document.fonts.ready);
  await p.pdf({ path: out, preferCSSPageSize: true, displayHeaderFooter: true, outline: true, tagged: true, headerTemplate: '<span></span>',
    footerTemplate: '<div style="font:8px sans-serif;color:#56665D;width:100%;padding:0 15mm;display:flex;justify-content:space-between"><span>Dukaan app, user manual</span><span class="pageNumber"></span></div>' });
  await b.close();
})();
