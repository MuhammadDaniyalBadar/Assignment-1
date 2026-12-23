/// The app's three languages. Code is written in Roman Urdu; [tr] looks the other two up.
library;

const languages = {'en': 'English', 'roman': 'Roman Urdu', 'ur': 'اردو'};

/// Set by AppState, which keeps the choice on the device.
String lang = 'roman';

/// [text] in the chosen language, with `{0}`, `{1}` filled from [args].
/// Text that is not in the list, such as a name someone typed, comes back as it is.
String tr(String text, [List<Object?> args = const []]) {
  final w = words[text];
  final t = switch (lang) { 'en' => w?.$1, 'ur' => w?.$2, _ => null } ?? text;
  return args.isEmpty ? t : t.replaceAllMapped(RegExp(r"\{(\d+)\}"), (m) => '${args[int.parse(m[1]!)]}');
}

/// The app's own name, which is not translated in English.
String get brand => lang == 'ur' ? 'دکان' : 'Dukaan';

/// A unit such as `goli` or `dabba`, in the plural where the language needs it.
String unitName(Object? name, int n) {
  final w = tr('$name');
  if (n.abs() == 1) return w;
  return switch (lang) {
    'en' => w.endsWith('x') ? '${w}es' : '${w}s',
    'ur' => const {'ڈبہ': 'ڈبے', 'گولی': 'گولیاں', 'بوتل': 'بوتلیں', 'ٹیوب': 'ٹیوبیں'}[w] ?? w,
    _ => w,
  };
}

/// Roman Urdu: (English, Urdu)
const words = <String, (String, String)>{
  // units, and other words that come from the data
  'goli': ('tablet', 'گولی'),
  'capsule': ('capsule', 'کیپسول'),
  'bottle': ('bottle', 'بوتل'),
  'sachet': ('sachet', 'ساشے'),
  'injection': ('injection', 'انجکشن'),
  'tube': ('tube', 'ٹیوب'),
  'piece': ('piece', 'عدد'),
  'dabba': ('box', 'ڈبہ'),
  'naqd': ('cash', 'نقد'),
  'udhaar': ('credit', 'ادھار'),
  'Maalik': ('Owner', 'مالک'),
  'Demo Medical Store': ('Demo Medical Store', 'ڈیمو میڈیکل اسٹور'),
  'Quaid-e-Azam Day': ('Quaid-e-Azam Day', 'یومِ قائداعظم'),
  'Sabzi aur gosht': ('Vegetables and meat', 'سبزی اور گوشت'),
  'Bachon ki fees': ('School fees', 'بچوں کی فیس'),
  'Petrol': ('Petrol', 'پیٹرول'),
  'Doodh wala': ('Milkman', 'دودھ والا'),
  'Chai aur khana': ('Tea and food', 'چائے اور کھانا'),
  'Bijli ka bill': ('Electricity bill', 'بجلی کا بل'),
  'Kacha bill': ('Plain bill', 'کچا بل'),
  'Tax har line mein shamil': ('Tax included in every line', 'ٹیکس ہر لائن میں شامل'),
  'Tax neeche alag likha': ('Tax written separately below', 'ٹیکس نیچے الگ لکھا'),
  'Kacha bill, tax nahi likha': ('Plain bill, no tax written', 'کچا بل، ٹیکس نہیں لکھا'),

  // pages
  'Aaj': ('Today', 'آج'),
  'Naya bill': ('New bill', 'نیا بل'),
  'Bills': ('Bills', 'بل'),
  'Purane bill aur wapsi': ('Old bills and returns', 'پرانے بل اور واپسی'),
  'Stock': ('Stock', 'اسٹاک'),
  'Udhaar': ('Credit', 'ادھار'),
  'Bill ki tasveer': ('Bill photo', 'بل کی تصویر'),
  'Distributor ka bill, tax khud': ('Distributor bill, tax worked out', 'ڈسٹری بیوٹر کا بل، ٹیکس خود'),
  'Maal aaya': ('Stock in', 'مال آیا'),
  'Bill haath se, shuru ki ginti': ('Bill by hand, opening count', 'بل ہاتھ سے، شروع کی گنتی'),
  'Order': ('Order', 'آرڈر'),
  'Kam stock distributor ko': ('Low stock to the distributor', 'کم اسٹاک ڈسٹری بیوٹر کو'),
  'Expiry': ('Expiry', 'ایکسپائری'),
  '6, 3 aur 1 mahina pehle': ('6, 3 and 1 month before', '6، 3 اور 1 مہینہ پہلے'),
  'Checks': ('Cheques', 'چیک'),
  'Clearing se pehle alert': ('Alert before clearing', 'کلیئرنگ سے پہلے الرٹ'),
  'Kharcha': ('Expenses', 'خرچہ'),
  'Ghar, larke aur dukaan': ('Home, staff and shop', 'گھر، ملازم اور دکان'),
  'Raat ki summary': ('Night summary', 'رات کا خلاصہ'),
  'Sale, munafa, bachat': ('Sales, profit, savings', 'سیل، منافع، بچت'),
  'Net band test': ('Offline test', 'نیٹ بند ٹیسٹ'),
  'Do device, ek stock': ('Two devices, one stock', 'دو ڈیوائس، ایک اسٹاک'),
  'Aur': ('More', 'مزید'),
  'Settings': ('Settings', 'سیٹنگز'),

  // shared
  ', ': (', ', '، '),
  'Haan': ('Yes', 'ہاں'),
  'Nahi': ('No', 'نہیں'),
  'Theek hai': ('OK', 'ٹھیک ہے'),
  'Haan, sahi hai': ('Yes, it is right', 'ہاں، صحیح ہے'),
  'Save': ('Save', 'محفوظ کریں'),
  'Rehne dein': ('Cancel', 'رہنے دیں'),
  'Hatayein': ('Remove', 'ہٹائیں'),
  'Naam': ('Name', 'نام'),
  'Message': ('Message', 'میسج'),
  'Copy': ('Copy', 'کاپی'),
  'Message tayyar hai. WhatsApp mein sirf Send dabana hai.': (
    'The message is ready. Just press Send in WhatsApp.',
    'میسج تیار ہے۔ واٹس ایپ میں صرف Send دبانا ہے۔'
  ),
  'Message copy ho gaya': ('Message copied', 'میسج کاپی ہو گیا'),
  'WhatsApp par bhejein': ('Send on WhatsApp', 'واٹس ایپ پر بھیجیں'),
  'WhatsApp nahi khula. Message copy karke bhejein.': (
    'WhatsApp did not open. Copy the message and send it.',
    'واٹس ایپ نہیں کھلا۔ میسج کاپی کر کے بھیجیں۔'
  ),
  'Demo': ('Demo', 'ڈیمو'),
  'Sync ruka hai': ('Sync stopped', 'سنک رکا ہے'),
  '{0} Sync hona baqi': ('{0} waiting to sync', '{0} سنک ہونا باقی'),
  'Sync': ('Synced', 'سنک'),
  'Net nahi': ('Offline', 'نیٹ نہیں'),
  'Dabba': ('Boxes', 'ڈبے'),
  'Sirf {0} hai': ('Only {0} in stock', 'صرف {0} ہے'),
  '1 dabba = {0} {1}': ('1 box = {0} {1}', '1 ڈبہ = {0} {1}'),
  'Kul: {0} {1}': ('Total: {0} {1}', 'کل: {0} {1}'),
  'Dawa ya company dhoondein': ('Search medicine or company', 'دوا یا کمپنی ڈھونڈیں'),
  'Koi dawa nahi mili': ('No medicine found', 'کوئی دوا نہیں ملی'),

  // today
  'Naqd': ('Cash', 'نقد'),
  'Udhaar wapas mila': ('Credit paid back', 'ادھار واپس ملا'),
  'Munafa': ('Profit', 'منافع'),
  'Dukaan ka kharcha': ('Shop expenses', 'دکان کا خرچہ'),
  'Bachat': ('Net savings', 'بچت'),
  '{0} batch ki khareed ki qeemat abhi nahi aayi': (
    'Purchase price still missing for {0} batches',
    '{0} بیچ کی خرید کی قیمت ابھی نہیں آئی'
  ),
  'Aaj ke kaam': ('To do today', 'آج کے کام'),
  'Sab theek hai, abhi koi kaam nahi': ('All is well, nothing to do now', 'سب ٹھیک ہے، ابھی کوئی کام نہیں'),
  'abhi nahi hua': ('not yet', 'ابھی نہیں ہوا'),
  'Is device ka aakhri Sync: {0}. Jis device ka net band ho us ke bill baad mein aayenge.': (
    'Last sync of this device: {0}. Bills from a device that is offline will come later.',
    'اس ڈیوائس کا آخری سنک: {0}۔ جس ڈیوائس کا نیٹ بند ہو اس کے بل بعد میں آئیں گے۔'
  ),
  'Stock dekh lein': ('Check the stock', 'اسٹاک دیکھ لیں'),
  '{0} ka check: {1}': ('Cheque to {0}: {1}', '{0} کا چیک: {1}'),
  '{0} {1} ko clear hoga': ('Clears on {0} {1}', '{0} {1} کو کلیئر ہوگا'),
  '{0} ko order bhejein': ('Send order to {0}', '{0} کو آرڈر بھیجیں'),
  '{0} dawaiyan kam hain': ('Medicines running low: {0}', '{0} دوائیاں کم ہیں'),
  '{0} batch 3 mahine mein expire': ('Batches expiring in 3 months: {0}', '{0} بیچ 3 مہینے میں ایکسپائر'),
  'Distributor ko list bhejein': ('Send the list to the distributor', 'ڈسٹری بیوٹر کو لسٹ بھیجیں'),
  '{0} customers ka udhaar': ('Customers with credit: {0}', '{0} گاہکوں کا ادھار'),
  'Kul {0}, message 1 tareekh ko': ('Total {0}, messages on the 1st', 'کل {0}، میسج 1 تاریخ کو'),
  'Raat 2 baje tayyar hoti hai, abhi bhi dekh sakte hain': (
    'Ready at 2 AM, you can also see it now',
    'رات 2 بجے تیار ہوتا ہے، ابھی بھی دیکھ سکتے ہیں'
  ),
  'Aaj ka munafa': ('Today’s profit', 'آج کا منافع'),
  '{0} ka munafa': ('Profit on {0}', '{0} کا منافع'),
  'Sale {0}, {1} bill': ('Sales {0}, bills: {1}', 'سیل {0}، {1} بل'),
  '{0} ki sale {1}': ('Sales on {0}: {1}', '{0} کی سیل {1}'),

  // bill
  'Bill {0} save ho gaya': ('Bill {0} saved', 'بل {0} محفوظ ہو گیا'),
  'Agla bill': ('Next bill', 'اگلا بل'),
  'Stock: {0}': ('Stock: {0}', 'اسٹاک: {0}'),
  'Stock khatam': ('Out of stock', 'اسٹاک ختم'),
  'dabba ': ('box ', 'ڈبہ '),
  'Dawa par tap karke bill mein daalein': ('Tap a medicine to add it to the bill', 'دوا پر ٹیپ کر کے بل میں ڈالیں'),
  'Customer ka naam': ('Customer name', 'گاہک کا نام'),
  'Kul {0}': ('Total {0}', 'کل {0}'),
  'Bill save': ('Save bill', 'بل محفوظ کریں'),
  'Bill number ya customer': ('Bill number or customer', 'بل نمبر یا گاہک'),
  'Koi bill nahi': ('No bills', 'کوئی بل نہیں'),
  'udhaar se kam': ('take off their credit', 'ادھار سے کم'),
  'customer ko wapas': ('give back to the customer', 'گاہک کو واپس'),
  'Wapsi {0} save ho gayi.\n\n{1} {2} karein.': (
    'Return {0} saved.\n\n{1}: {2}.',
    'واپسی {0} محفوظ ہو گئی۔\n\n{1} {2} کریں۔'
  ),
  'Bill {0}': ('Bill {0}', 'بل {0}'),
  'Dawaiyan': ('Medicines', 'دوائیاں'),
  'Wapsi save': ('Save return', 'واپسی محفوظ کریں'),
  '  ({0} wapas)': ('  ({0} returned)', '  ({0} واپس)'),
  'Poora wapas': ('All returned', 'پورا واپس'),
  'Kitni wapas?': ('How many returned?', 'کتنی واپس؟'),
  'Wapsi': ('Return', 'واپسی'),
  'Wapas: {0}': ('Returning: {0}', 'واپس: {0}'),
  'Dawa kharab hai, bechne wale stock mein na daalein': (
    'Damaged, do not put it back in stock for sale',
    'دوا خراب ہے، بیچنے والے اسٹاک میں نہ ڈالیں'
  ),

  // udhaar
  'Logon se lena hai': ('Customers owe you', 'لوگوں سے لینا ہے'),
  'Mahine ke message ({0})': ('Monthly messages ({0})', 'مہینے کے میسج ({0})'),
  'Mahine ke message': ('Monthly messages', 'مہینے کے میسج'),
  'Customers': ('Customers', 'گاہک'),
  'Naya': ('New', 'نیا'),
  'Naya customer': ('New customer', 'نیا گاہک'),
  'WhatsApp number': ('WhatsApp number', 'واٹس ایپ نمبر'),
  'Abhi koi customer nahi': ('No customers yet', 'ابھی کوئی گاہک نہیں'),
  'Abhi koi udhaar nahi': ('No credit yet', 'ابھی کوئی ادھار نہیں'),
  'Aakhri: {0}': ('Last: {0}', 'آخری: {0}'),
  'Baqaya': ('Balance due', 'بقایا'),
  'Baqaya {0}': ('Balance due {0}', 'بقایا {0}'),
  'baqaya {0}': ('balance {0}', 'بقایا {0}'),
  'Raqam mili': ('Payment received', 'رقم ملی'),
  'Kitne diye (Rs)': ('How much was paid (Rs)', 'کتنے دیے (Rs)'),
  'Khata': ('Account', 'کھاتہ'),
  'Wapsi {0}': ('Return {0}', 'واپسی {0}'),
  '{0} / {1} WhatsApp mein khul gaye. Har mahine ki 1 tareekh ko ye list tayyar hogi.': (
    '{0} / {1} opened in WhatsApp. This list is ready on the 1st of every month.',
    '{0} / {1} واٹس ایپ میں کھل گئے۔ ہر مہینے کی 1 تاریخ کو یہ لسٹ تیار ہوگی۔'
  ),
  'Assalam o alaikum {0},\n{1} ka khata:\n\nPichla baqaya: {2}\nIs mahine ki dawai: {3}\nAap ne diye: {4}\n*Kul baqaya: {5}*\n\nShukriya, {6}': (
    'Assalam o alaikum {0},\nYour account for {1}:\n\nPrevious balance: {2}\nMedicines this month: {3}\nYou paid: {4}\n*Total due: {5}*\n\nThank you, {6}',
    'السلام علیکم {0}،\n{1} کا کھاتہ:\n\nپچھلا بقایا: {2}\nاس مہینے کی دوائی: {3}\nآپ نے دیے: {4}\n*کل بقایا: {5}*\n\nشکریہ، {6}'
  ),
  'Customer ka naam likhein': ('Enter the customer’s name', 'گاہک کا نام لکھیں'),
  'Raqam likhein': ('Enter the amount', 'رقم لکھیں'),

  // kharcha
  'Ghar': ('Home', 'گھر'),
  'Larke': ('Staff', 'ملازم'),
  'Dukaan': ('Shop', 'دکان'),
  'Ghar ka kharcha': ('Home expenses', 'گھر کا خرچہ'),
  '{0} ne liye': ('{0} took', '{0} نے لیے'),
  'Raqam (Rs)': ('Amount (Rs)', 'رقم (Rs)'),
  'Wajah (agar ho)': ('Reason (optional)', 'وجہ (اگر ہو)'),
  'Kis cheez ka kharcha': ('What was it for', 'کس چیز کا خرچہ'),
  'Dukaan ke munafe se nahi kaatta': ('Not taken from the shop’s profit', 'دکان کے منافع سے نہیں کٹتا'),
  'Munafe se kaat kar bachat banti hai': ('Taken off the profit to give savings', 'منافع سے کاٹ کر بچت بنتی ہے'),
  'Kharcha likhein': ('Add expense', 'خرچہ لکھیں'),
  'Is mahine koi kharcha nahi': ('No expenses this month', 'اس مہینے کوئی خرچہ نہیں'),
  'Salary de di': ('Salary paid', 'تنخواہ دے دی'),
  'Salary': ('Salary', 'تنخواہ'),
  'Is mahine liye': ('Taken this month', 'اس مہینے لیے'),
  'Dene hain': ('Left to pay', 'دینے ہیں'),
  'Advance': ('Advance', 'ایڈوانس'),
  '{0} ko {1} de diye?': ('Paid {1} to {0}?', '{0} کو {1} دے دیے؟'),
  'Naya larka ya salary badlein': ('New staff or change salary', 'نیا ملازم یا تنخواہ بدلیں'),
  'Larke ki salary': ('Staff salary', 'ملازم کی تنخواہ'),
  'Mahine ki salary (Rs)': ('Monthly salary (Rs)', 'مہینے کی تنخواہ (Rs)'),
  'Naam aur salary likhein': ('Enter the name and salary', 'نام اور تنخواہ لکھیں'),
  'Kis cheez ka kharcha, wo likhein': ('Write what the expense was for', 'کس چیز کا خرچہ، وہ لکھیں'),
  'Larka chunein': ('Choose the staff member', 'ملازم چنیں'),

  // checks
  '{0} check baqi': ('Cheques to clear: {0}', '{0} چیک باقی'),
  'Naya check': ('New cheque', 'نیا چیک'),
  'Bank ki chutti': ('Bank holiday', 'بینک کی چھٹی'),
  'Koi check baqi nahi': ('No cheques to clear', 'کوئی چیک باقی نہیں'),
  'Chutti: {0}, {1}': ('Holiday: {0}, {1}', 'چھٹی: {0}، {1}'),
  'Tareekh guzar gayi': ('Date has passed', 'تاریخ گزر گئی'),
  'Aaj clear hoga': ('Clears today', 'آج کلیئر ہوگا'),
  '{0} din baqi': ('Days left: {0}', '{0} دن باقی'),
  'Clearing {0} {1}': ('Clears {0} {1}', 'کلیئرنگ {0} {1}'),
  'Check par {0} {1} hai. Bank band hoga, is liye agla kaam ka din.': (
    'The cheque says {0} {1}. The bank will be closed, so it clears on the next working day.',
    'چیک پر {0} {1} ہے۔ بینک بند ہوگا، اس لیے اگلا کام کا دن۔'
  ),
  '{0} {1}, din 11 baje': ('{0} {1}, 11 AM', '{0} {1}، دن 11 بجے'),
  'Bank khula hai, paise dekh lein': ('The bank is open, check your balance', 'بینک کھلا ہے، پیسے دیکھ لیں'),
  '{0} shuru hote hi, raat 12 baje': ('{0}, 12 midnight as the day starts', '{0} شروع ہوتے ہی، رات 12 بجے'),
  'Aaj {0} clear honge': ('{0} will clear today', 'آج {0} کلیئر ہوں گے'),
  'Check ki yaad-dihani': ('Cheque reminder', 'چیک کی یاد دہانی'),
  '*Check clear hone wala hai*\n\n{0}: {1}\n{2} {3}\n{4} {5}\n\nAccount mein paise dekh lein.': (
    '*A cheque is about to clear*\n\n{0}: {1}\n{2} {3}\n{4} {5}\n\nPlease check the account balance.',
    '*چیک کلیئر ہونے والا ہے*\n\n{0}: {1}\n{2} {3}\n{4} {5}\n\nاکاؤنٹ میں پیسے دیکھ لیں۔'
  ),
  '{0} ka {1} ka check clear ho gaya?': ('Has the {1} cheque to {0} cleared?', '{0} کا {1} کا چیک کلیئر ہو گیا؟'),
  'Clear ho gaya': ('Cleared', 'کلیئر ہو گیا'),
  'Kis ko diya': ('Given to', 'کس کو دیا'),
  'Check number': ('Cheque number', 'چیک نمبر'),
  'Check ki tareekh': ('Cheque date', 'چیک کی تاریخ'),
  'Check ki tareekh chunein': ('Choose the cheque date', 'چیک کی تاریخ چنیں'),
  'Kaunsi chutti (jaise Eid)': ('Which holiday (such as Eid)', 'کون سی چھٹی (جیسے عید)'),
  'Tareekh': ('Date', 'تاریخ'),
  'Naam aur tareekh dono chahiye': ('Name and date are both needed', 'نام اور تاریخ دونوں چاہئیں'),
  'Kis ko diya, wo naam likhein': ('Write who it was given to', 'کس کو دیا، وہ نام لکھیں'),

  // order and expiry
  'Koi dawa kam nahi. Abhi order ki zaroorat nahi.': (
    'Nothing is low. No order needed now.',
    'کوئی دوا کم نہیں۔ ابھی آرڈر کی ضرورت نہیں۔'
  ),
  '{0} kam': ('{0} low', '{0} کم'),
  'Bacha hai: {0}': ('Left: {0}', 'بچا ہے: {0}'),
  'Kam karein': ('Less', 'کم کریں'),
  'Zyada karein': ('More', 'زیادہ کریں'),
  'Order bhejein': ('Send order', 'آرڈر بھیجیں'),
  '{0} ka order': ('Order for {0}', '{0} کا آرڈر'),
  'Assalam o alaikum {0},\n{1} ka order:\n\n{2}\n\nShukriya': (
    'Assalam o alaikum {0},\nOrder from {1}:\n\n{2}\n\nThank you',
    'السلام علیکم {0}،\n{1} کا آرڈر:\n\n{2}\n\nشکریہ'
  ),
  'Distributor': ('Distributor', 'ڈسٹری بیوٹر'),
  'Expire ho chuki': ('Already expired', 'ایکسپائر ہو چکی'),
  '1 mahine mein': ('Within 1 month', '1 مہینے میں'),
  '3 mahine mein': ('Within 3 months', '3 مہینے میں'),
  '6 mahine mein': ('Within 6 months', '6 مہینے میں'),
  '6 mahine mein expire hone wala maal': ('Stock expiring within 6 months', '6 مہینے میں ایکسپائر ہونے والا مال'),
  'Khareed ki qeemat par': ('At purchase price', 'خرید کی قیمت پر'),
  '{0} ko list': ('List to {0}', '{0} کو لسٹ'),
  '{0} ko expiry list': ('Expiry list for {0}', '{0} کو ایکسپائری لسٹ'),
  '6 mahine tak koi dawa expire nahi': ('Nothing expires in the next 6 months', '6 مہینے تک کوئی دوا ایکسپائر نہیں'),
  '{0}, batch {1}\n{2}': ('{0}, batch {1}\n{2}', '{0}، بیچ {1}\n{2}'),
  '{0}. {1}, batch {2}, expiry {3}, {4} {5}': (
    '{0}. {1}, batch {2}, expiry {3}, {4} {5}',
    '{0}. {1}، بیچ {2}، ایکسپائری {3}، {4} {5}'
  ),
  'Assalam o alaikum {0},\nYe dawaiyan 6 mahine mein expire ho rahi hain. Wapsi ya tabdeeli bata dein:\n\n{1}\n\nShukriya, {2}': (
    'Assalam o alaikum {0},\nThese medicines expire within 6 months. Please tell us about return or exchange:\n\n{1}\n\nThank you, {2}',
    'السلام علیکم {0}،\nیہ دوائیاں 6 مہینے میں ایکسپائر ہو رہی ہیں۔ واپسی یا تبدیلی بتا دیں:\n\n{1}\n\nشکریہ، {2}'
  ),

  // summary
  'Kal': ('Yesterday', 'کل'),
  'Parson': ('2 days ago', 'پرسوں'),
  'Raat 2 baje se agli raat 2 baje tak': ('From 2 AM to 2 AM the next night', 'رات 2 بجے سے اگلی رات 2 بجے تک'),
  'Sale ({0} bill)': ('Sales (bills: {0})', 'سیل ({0} بل)'),
  'Summary bhejein': ('Send summary', 'خلاصہ بھیجیں'),
  'Kal koi check nahi.': ('No cheque tomorrow.', 'کل کوئی چیک نہیں۔'),
  'Kal check: {0}': ('Cheques tomorrow: {0}', 'کل چیک: {0}'),
  '*{0}: {1} {2}*\n\nSale: {3} ({4} bill)\nNaqd: {5}\nUdhaar: {6}\nUdhaar wapas mila: {7}\n\nMunafa: {8}\nDukaan ka kharcha: {9}\n*Bachat: {10}*\n\n{11}\nKam stock: {12} dawaiyan': (
    '*{0}: {1} {2}*\n\nSales: {3} (bills: {4})\nCash: {5}\nCredit: {6}\nCredit paid back: {7}\n\nProfit: {8}\nShop expenses: {9}\n*Net savings: {10}*\n\n{11}\nMedicines running low: {12}',
    '*{0}: {1} {2}*\n\nسیل: {3} ({4} بل)\nنقد: {5}\nادھار: {6}\nادھار واپس ملا: {7}\n\nمنافع: {8}\nدکان کا خرچہ: {9}\n*بچت: {10}*\n\n{11}\nکم اسٹاک: {12} دوائیاں'
  ),

  // bill photo
  '{0} dawaiyan stock mein aa gayin': ('Medicines added to stock: {0}', '{0} دوائیاں اسٹاک میں آ گئیں'),
  'Bill parha ja raha hai...': ('Reading the bill...', 'بل پڑھا جا رہا ہے...'),
  'Bill ki tasveer lein, baqi app karegi': ('Take a photo of the bill, the app does the rest', 'بل کی تصویر لیں، باقی ایپ کرے گی'),
  'Dawa, tadaad, batch, expiry aur 0.5% tax khud bhar jayega. Aap dekh kar "Theek hai" dabayenge, tab hi stock barhega.': (
    'Medicine, quantity, batch, expiry and 0.5% tax fill in by themselves. Stock goes up only after you check it and press OK.',
    'دوا، تعداد، بیچ، ایکسپائری اور 0.5% ٹیکس خود بھر جائے گا۔ آپ دیکھ کر "ٹھیک ہے" دبائیں گے، تب ہی اسٹاک بڑھے گا۔'
  ),
  'Namoona app mein camera aur AI nahi lagi. Neeche se ek namoona bill chun kar dekhein.': (
    'The demo has no camera or AI yet. Choose a sample bill below to try it.',
    'نمونہ ایپ میں کیمرہ اور AI نہیں لگی۔ نیچے سے ایک نمونہ بل چن کر دیکھیں۔'
  ),
  'Namoona bill': ('Sample bills', 'نمونہ بل'),
  '{0}\n{1} dawaiyan': ('{0}\nMedicines: {1}', '{0}\n{1} دوائیاں'),
  '{0}, bill {1}': ('{0}, bill {1}', '{0}، بل {1}'),
  'Doosra bill': ('Another bill', 'دوسرا بل'),
  '{0} {1}, batch {2}, expiry {3}': ('{0} {1}, batch {2}, expiry {3}', '{0} {1}، بیچ {2}، ایکسپائری {3}'),
  'tax {0}': ('tax {0}', 'ٹیکس {0}'),
  '{0} saaf nahi parha gaya': ('{0} could not be read clearly', '{0} صاف نہیں پڑھا گیا'),
  'Bill se milayein: {0} dabba, batch {1}': ('Compare with the bill: {0} boxes, batch {1}', 'بل سے ملائیں: {0} ڈبے، بیچ {1}'),
  'Tax har line mein pehle se shamil hai. App kuch nahi jorti.': (
    'Tax is already in every line. The app adds nothing.',
    'ٹیکس ہر لائن میں پہلے سے شامل ہے۔ ایپ کچھ نہیں جوڑتی۔'
  ),
  'Tax neeche alag likha tha. App ne har dawa par us ki raqam ke hisaab se baant diya.': (
    'Tax was written separately below. The app shared it across the medicines by their amounts.',
    'ٹیکس نیچے الگ لکھا تھا۔ ایپ نے ہر دوا پر اس کی رقم کے حساب سے بانٹ دیا۔'
  ),
  'Is bill par tax nahi likha.': ('No tax is written on this bill.', 'اس بل پر ٹیکس نہیں لکھا۔'),
  'Har dawa par 0.5% tax lagayein': ('Add 0.5% tax to every medicine', 'ہر دوا پر 0.5% ٹیکس لگائیں'),
  'Dawaiyon ki raqam': ('Medicines', 'دوائیوں کی رقم'),
  'Tax': ('Tax', 'ٹیکس'),
  'shamil hai': ('included', 'شامل ہے'),
  'Kul khareed': ('Total purchase', 'کل خرید'),
  'Lines ka jor bill ke barabar hai': ('Lines add up to the bill total', 'لائنوں کا جوڑ بل کے برابر ہے'),
  'Theek hai, stock mein daalein': ('OK, add to stock', 'ٹھیک ہے، اسٹاک میں ڈالیں'),

  // stock in
  'Dawa chunein': ('Choose medicine', 'دوا چنیں'),
  'Nayi dawa': ('New medicine', 'نئی دوا'),
  'Maal stock mein aa gaya': ('Added to stock', 'مال اسٹاک میں آ گیا'),
  'Distributor bill': ('Distributor bill', 'ڈسٹری بیوٹر بل'),
  'Shuru ki ginti': ('Opening count', 'شروع کی گنتی'),
  'Bill number': ('Bill number', 'بل نمبر'),
  '{0}  expiry {1}  {2}': ('{0}  expiry {1}  {2}', '{0}  ایکسپائری {1}  {2}'),
  'Dawa daalein': ('Add medicine', 'دوا ڈالیں'),
  'Bill par likhi kul raqam (Rs)': ('Total written on the bill (Rs)', 'بل پر لکھی کل رقم (Rs)'),
  'Lines ka jor: {0}': ('Sum of lines: {0}', 'لائنوں کا جوڑ: {0}'),
  'Tadaad likhein': ('Enter the quantity', 'تعداد لکھیں'),
  'Expiry ka mahina aur saal likhein': ('Enter the expiry month and year', 'ایکسپائری کا مہینہ اور سال لکھیں'),
  'Khareed ki raqam likhein': ('Enter the purchase amount', 'خرید کی رقم لکھیں'),
  'Expiry mahina': ('Expiry month', 'ایکسپائری مہینہ'),
  'Expiry saal': ('Expiry year', 'ایکسپائری سال'),
  'Batch number (agar ho)': ('Batch number (optional)', 'بیچ نمبر (اگر ہو)'),
  'Is line ki kul khareed, tax samet (Rs)': ('Line total with tax (Rs)', 'اس لائن کی کل خرید، ٹیکس سمیت (Rs)'),
  'Daalein': ('Add', 'ڈالیں'),

  // stock
  'Sab': ('All', 'سب'),
  'Kam': ('Low', 'کم'),
  'Kharab': ('Damaged', 'خراب'),
  'Expire': ('Expired', 'ایکسپائر'),
  'expire: {0}': ('expired: {0}', 'ایکسپائر: {0}'),
  'kharab: {0}': ('damaged: {0}', 'خراب: {0}'),
  '  kharab: {0}': ('  damaged: {0}', '  خراب: {0}'),
  'Khatam': ('Finished', 'ختم'),
  'Dawa badlein': ('Edit medicine', 'دوا بدلیں'),
  'Company': ('Company', 'کمپنی'),
  'Sab se chhoti unit': ('Smallest unit', 'سب سے چھوٹی اکائی'),
  'Ek dabbe mein kitni {0}': ('How many {0} in one box', 'ایک ڈبے میں کتنی {0}'),
  'Poore dabbe ki bechne ki qeemat (Rs)': ('Selling price of a full box (Rs)', 'پورے ڈبے کی بیچنے کی قیمت (Rs)'),
  'Alert jab is se kam ho ({0})': ('Alert when below ({0})', 'الرٹ جب اس سے کم ہو ({0})'),
  'Batch, jo pehle bikega wo upar': ('Batches, the next to sell on top', 'بیچ، جو پہلے بکے گا وہ اوپر'),
  'Abhi koi maal nahi aaya': ('No stock has come in yet', 'ابھی کوئی مال نہیں آیا'),
  '  Batch {0}': ('  Batch {0}', '  بیچ {0}'),
  'Expiry {0}{1}': ('Expiry {0}{1}', 'ایکسپائری {0}{1}'),
  'Ginti': ('Count', 'گنتی'),
  'Asal ginti': ('Actual count', 'اصل گنتی'),
  'App mein {0} {1} hai. Pehle sab device Sync kar lein, warna baqi bill baad mein phir se katenge.': (
    'The app shows {0} {1}. Sync every device first, or bills still waiting will be taken off again later.',
    'ایپ میں {0} {1} ہے۔ پہلے سب ڈیوائس سنک کر لیں، ورنہ باقی بل بعد میں پھر سے کٹیں گے۔'
  ),
  'Haath se gini hui {0}': ('Counted by hand ({0})', 'ہاتھ سے گنی ہوئی {0}'),
  'Wajah': ('Reason', 'وجہ'),

  // offline test
  'Mobile': ('Mobile', 'موبائل'),
  'Computer': ('Computer', 'کمپیوٹر'),
  'Net band karein, dono se bechein, phir net on karein. Stock dono par khud barabar ho jata hai.': (
    'Turn the net off, sell on both, then turn it on. Stock becomes equal on both by itself.',
    'نیٹ بند کریں، دونوں سے بیچیں، پھر نیٹ آن کریں۔ اسٹاک دونوں پر خود برابر ہو جاتا ہے۔'
  ),
  'Server ka stock': ('Stock on the server', 'سرور کا اسٹاک'),
  'Sab ka hisaab barabar hai': ('Everything matches', 'سب کا حساب برابر ہے'),
  '{0} bill abhi raaste mein hain': ('Bills still on the way: {0}', '{0} بل ابھی راستے میں ہیں'),
  'Dobara shuru karein': ('Start again', 'دوبارہ شروع کریں'),
  'Yahan do device ek hi screen par dikhaye gaye hain. Bill, stock aur Sync ka code asli hai, server namoone ka hai.': (
    'Two devices are shown here on one screen. The bill, stock and sync code is real, the server is a sample.',
    'یہاں دو ڈیوائس ایک ہی اسکرین پر دکھائے گئے ہیں۔ بل، اسٹاک اور سنک کا کوڈ اصلی ہے، سرور نمونے کا ہے۔'
  ),
  'Panadol stock': ('Panadol stock', 'پیناڈول اسٹاک'),
  'Sync ho gaya': ('Synced', 'سنک ہو گیا'),
  '{0} bill baqi': ('{0} waiting', '{0} بل باقی'),
  '{0} bechein': ('Sell {0}', '{0} بیچیں'),
  'Net on': ('Net on', 'نیٹ آن'),
  'Net band': ('Net off', 'نیٹ بند'),

  // login and settings
  'Zubaan': ('Language', 'زبان'),
  'Namoona dukaan. Jo bhi karein, sirf is device mein rahega.': (
    'A sample shop. Whatever you do stays on this device.',
    'نمونہ دکان۔ جو بھی کریں، صرف اس ڈیوائس میں رہے گا۔'
  ),
  'Maalik ban kar dekhein': ('Open as owner', 'مالک بن کر دیکھیں'),
  'Larka ban kar dekhein': ('Open as staff', 'ملازم بن کر دیکھیں'),
  'Ye login band kar diya gaya hai. Is device ke baqi bill bhejne ke liye maalik login kare.': (
    'This login has been turned off. The owner must log in to send the bills left on this device.',
    'یہ لاگ اِن بند کر دیا گیا ہے۔ اس ڈیوائس کے باقی بل بھیجنے کے لیے مالک لاگ اِن کرے۔'
  ),
  'Login': ('Login', 'لاگ اِن'),
  'Code hai': ('I have a code', 'کوڈ ہے'),
  'Nayi dukaan': ('New shop', 'نئی دکان'),
  'Maalik ka diya hua code': ('Code from the owner', 'مالک کا دیا ہوا کوڈ'),
  'Dukaan ka naam': ('Shop name', 'دکان کا نام'),
  'Aap ka naam': ('Your name', 'آپ کا نام'),
  'Email': ('Email', 'ای میل'),
  'Password': ('Password', 'پاس ورڈ'),
  'Intezar karein...': ('Please wait...', 'انتظار کریں...'),
  'Aage': ('Next', 'آگے'),
  'Email aur password likhein': ('Enter email and password', 'ای میل اور پاس ورڈ لکھیں'),
  'Maalik se mila hua code likhein': ('Enter the code from the owner', 'مالک سے ملا ہوا کوڈ لکھیں'),
  'Dukaan aur apna naam likhein': ('Enter the shop’s name and yours', 'دکان اور اپنا نام لکھیں'),
  'Kam se kam 4 hindse likhein': ('Enter at least 4 digits', 'کم سے کم 4 ہندسے لکھیں'),
  'Dono PIN alag hain, dobara chunein': ('The PINs do not match, choose again', 'دونوں PIN الگ ہیں، دوبارہ چنیں'),
  '{0}, PIN likhein': ('{0}, enter your PIN', '{0}، PIN لکھیں'),
  'Is device ke liye naya PIN chunein': ('Choose a new PIN for this device', 'اس ڈیوائس کے لیے نیا PIN چنیں'),
  'Wohi PIN dobara likhein': ('Enter the same PIN again', 'وہی PIN دوبارہ لکھیں'),
  'PIN bhool gaye': ('Forgot PIN', 'PIN بھول گئے'),
  'PIN bhool gaye? Password se kholein': ('Forgot PIN? Open with password', 'PIN بھول گئے؟ پاس ورڈ سے کھولیں'),
  'Kholein': ('Open', 'کھولیں'),
  'Email par link aaya hai. Us par click karke login karein.': (
    'A link was sent to your email. Click it, then log in.',
    'ای میل پر لنک آیا ہے۔ اس پر کلک کر کے لاگ اِن کریں۔'
  ),
  'Login nahi hua: {0}': ('Login failed: {0}', 'لاگ اِن نہیں ہوا: {0}'),
  'Ye login kisi dukaan mein shamil nahi': ('This login is not part of any shop', 'یہ لاگ اِن کسی دکان میں شامل نہیں'),
  'Ye login band hai. Maalik se baat karein.': ('This login is turned off. Talk to the owner.', 'یہ لاگ اِن بند ہے۔ مالک سے بات کریں۔'),
  'Code ghalat ya purana hai': ('The code is wrong or has expired', 'کوڈ غلط یا پرانا ہے'),
  'Server: {0}': ('Server: {0}', 'سرور: {0}'),
  'Pehli dafa login ke liye net chahiye': ('The first login needs internet', 'پہلی دفعہ لاگ اِن کے لیے نیٹ چاہیے'),
  '{0} second baad koshish karein': ('Try again in {0} seconds', '{0} سیکنڈ بعد کوشش کریں'),
  'PIN ghalat hai': ('Wrong PIN', 'PIN غلط ہے'),
  'Is ke liye net chahiye': ('This needs internet', 'اس کے لیے نیٹ چاہیے'),
  '{0} ka code:\n\n{1}\n\nApp mein "Code hai" chun kar ye likhe. Code ek dafa aur 24 ghante tak chalega.': (
    'Code for {0}:\n\n{1}\n\nIn the app, choose "I have a code" and enter it. The code works once, for 24 hours.',
    '{0} کا کوڈ:\n\n{1}\n\nایپ میں "کوڈ ہے" چن کر یہ لکھے۔ کوڈ ایک دفعہ اور 24 گھنٹے تک چلے گا۔'
  ),
  'Logout se dukaan ka hisaab is device se mit jayega. Server par mehfooz rahega. Logout karein?': (
    'Logging out erases the shop’s records from this device. They stay safe on the server. Log out?',
    'لاگ آؤٹ سے دکان کا حساب اس ڈیوائس سے مٹ جائے گا۔ سرور پر محفوظ رہے گا۔ لاگ آؤٹ کریں؟'
  ),
  'maalik': ('owner', 'مالک'),
  'larka': ('staff', 'ملازم'),
  '{0}  Device {1}': ('{0}  Device {1}', '{0}  ڈیوائس {1}'),
  '{0} entries Sync hona baqi': ('Entries waiting to sync: {0}', '{0} اندراج سنک ہونا باقی'),
  'Aakhri Sync: {0}': ('Last sync: {0}', 'آخری سنک: {0}'),
  'Sync karein': ('Sync now', 'سنک کریں'),
  'Dukaan ke log': ('People in the shop', 'دکان کے لوگ'),
  'Larka shamil karein': ('Add staff', 'ملازم شامل کریں'),
  'login band': ('login off', 'لاگ اِن بند'),
  'Screen lock karein': ('Lock the screen', 'اسکرین لاک کریں'),
  'Maalik ya larka badlein': ('Switch owner or staff', 'مالک یا ملازم بدلیں'),
  'Namoona dukaan dobara shuru karein': ('Start the sample shop again', 'نمونہ دکان دوبارہ شروع کریں'),
  'Aap ki daali hui entries mit jayengi': ('What you entered will be erased', 'آپ کے ڈالے ہوئے اندراج مٹ جائیں گے'),
  'Namoona dukaan shuru se bana dein? Aap ki daali hui entries mit jayengi.': (
    'Make the sample shop again from the start? What you entered will be erased.',
    'نمونہ دکان شروع سے بنا دیں؟ آپ کے ڈالے ہوئے اندراج مٹ جائیں گے۔'
  ),
  'Logout': ('Log out', 'لاگ آؤٹ'),
  'Larke ka naam': ('Staff member’s name', 'ملازم کا نام'),
  'Code banayein': ('Make code', 'کوڈ بنائیں'),

  // rules
  'Ye kaam sirf maalik kar sakta hai': ('Only the owner can do this', 'یہ کام صرف مالک کر سکتا ہے'),
  'Dawa nahi mili': ('Medicine not found', 'دوا نہیں ملی'),
  'Dawa ka naam likhein': ('Enter the medicine’s name', 'دوا کا نام لکھیں'),
  'Dabbe mein kam se kam 1 hona chahiye': ('A box must hold at least 1', 'ڈبے میں کم سے کم 1 ہونا چاہیے'),
  'Dabbe ki qeemat likhein': ('Enter the price of a box', 'ڈبے کی قیمت لکھیں'),
  'Koi dawa nahi likhi': ('No medicine was entered', 'کوئی دوا نہیں لکھی'),
  'Lines ka jor {0} hai, bill par {1} likha hai': (
    'The lines add up to {0}, but the bill says {1}',
    'لائنوں کا جوڑ {0} ہے، بل پر {1} لکھا ہے'
  ),
  '{0}: tadaad likhein': ('{0}: enter the quantity', '{0}: تعداد لکھیں'),
  '{0}: qeemat ghalat hai': ('{0}: the price is wrong', '{0}: قیمت غلط ہے'),
  '{0}: expiry ghalat hai': ('{0}: the expiry is wrong', '{0}: ایکسپائری غلط ہے'),
  '{0}: {1} {2} likha hai, pehle zyada se zyada {3} aaya tha. Kya ye sahi hai?': (
    '{0}: you entered {1} {2}, but the most that ever came in was {3}. Is this right?',
    '{0}: {1} {2} لکھا ہے، پہلے زیادہ سے زیادہ {3} آیا تھا۔ کیا یہ صحیح ہے؟'
  ),
  'Ginti ghalat hai': ('The count is wrong', 'گنتی غلط ہے'),
  'Wajah likhein': ('Enter the reason', 'وجہ لکھیں'),
  'Bill khali hai': ('The bill is empty', 'بل خالی ہے'),
  'Udhaar ke liye customer ka naam likhein': ('Enter the customer’s name for credit', 'ادھار کے لیے گاہک کا نام لکھیں'),
  '{0}: stock mein sirf {1} {2} hai': ('{0}: only {1} {2} in stock', '{0}: اسٹاک میں صرف {1} {2} ہے'),
  'Wapsi ki dawa chunein': ('Choose what is being returned', 'واپسی کی دوا چنیں'),
  'Wapsi ki tadaad likhein': ('Enter the quantity returned', 'واپسی کی تعداد لکھیں'),
  '{0}: bill se zyada wapsi nahi ho sakti': ('{0}: cannot return more than was sold', '{0}: بل سے زیادہ واپسی نہیں ہو سکتی'),
  'Bill nahi mila': ('Bill not found', 'بل نہیں ملا'),
  '{0}: stock {1} ho gaya. Shayad do device par ek saath biki, ginti kar lein.': (
    '{0}: stock went to {1}. It may have been sold on two devices at once, please count it.',
    '{0}: اسٹاک {1} ہو گیا۔ شاید دو ڈیوائس پر ایک ساتھ بکی، گنتی کر لیں۔'
  ),
  'Bill {0}: bill se zyada wapsi hui. Shayad do device par ek hi wapsi hui.': (
    'Bill {0}: more was returned than sold. The same return may have been made on two devices.',
    'بل {0}: بل سے زیادہ واپسی ہوئی۔ شاید دو ڈیوائس پر ایک ہی واپسی ہوئی۔'
  ),
  'Server ne {0} nahi liya ({1}).': ('The server did not accept {0} ({1}).', 'سرور نے {0} نہیں لیا ({1})۔'),
  '{0}: device aur server ka stock barabar nahi ({1}).': (
    '{0}: stock on the device and the server do not match ({1}).',
    '{0}: ڈیوائس اور سرور کا اسٹاک برابر نہیں ({1})۔'
  ),
  'Is device mein doosri dukaan ka hisaab hai. Pehle logout karein.': (
    'This device holds another shop’s records. Log out first.',
    'اس ڈیوائس میں دوسری دکان کا حساب ہے۔ پہلے لاگ آؤٹ کریں۔'
  ),
  '{0} ke {1} entries Sync hona baqi hain. Pehle wo ya maalik login kare.': (
    '{1} entries by {0} are waiting to sync. They or the owner must log in first.',
    '{0} کے {1} اندراج سنک ہونا باقی ہیں۔ پہلے وہ یا مالک لاگ اِن کرے۔'
  ),
  '{0} entries Sync hona baqi hain. Net aane par logout karein.': (
    '{0} entries are waiting to sync. Log out when the net is back.',
    '{0} اندراج سنک ہونا باقی ہیں۔ نیٹ آنے پر لاگ آؤٹ کریں۔'
  ),
};
