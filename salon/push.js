// Web Push with no dependencies: VAPID signing (RFC 8292) + aes128gcm payload encryption (RFC 8291).
// Sends "new booking" alerts to the owner's phone even when the dashboard is closed or the phone is locked.
const crypto = require('node:crypto');

const b64u = (buf) => Buffer.from(buf).toString('base64url');
const unb64u = (s) => Buffer.from(String(s), 'base64url');
const hmac = (key, data) => crypto.createHmac('sha256', key).update(data).digest();

// One server key pair, kept in the database so phones stay subscribed across restarts and deploys.
function keys(db) {
  db.exec('CREATE TABLE IF NOT EXISTS settings (k TEXT PRIMARY KEY, v TEXT NOT NULL)');
  let row = db.prepare("SELECT v FROM settings WHERE k='vapid'").get();
  if (!row) {
    const jwk = crypto.generateKeyPairSync('ec', { namedCurve: 'prime256v1' }).privateKey.export({ format: 'jwk' });
    row = { v: JSON.stringify(jwk) };
    db.prepare("INSERT INTO settings (k, v) VALUES ('vapid', ?)").run(row.v);
  }
  const jwk = JSON.parse(row.v);
  return { privateKey: crypto.createPrivateKey({ key: jwk, format: 'jwk' }), publicRaw: Buffer.concat([Buffer.from([4]), unb64u(jwk.x), unb64u(jwk.y)]) };
}

// RFC 8291: encrypt for the browser's p256dh key + auth secret. salt/ecdh are injectable for tests.
function encrypt(p256dh, auth, payload, { salt = crypto.randomBytes(16), ecdh } = {}) {
  const ua = unb64u(p256dh);
  if (!ecdh) { ecdh = crypto.createECDH('prime256v1'); ecdh.generateKeys(); }
  const asPub = ecdh.getPublicKey();
  const prkKey = hmac(unb64u(auth), ecdh.computeSecret(ua));
  const ikm = hmac(prkKey, Buffer.concat([Buffer.from('WebPush: info\0'), ua, asPub, Buffer.from([1])]));
  const prk = hmac(salt, ikm);
  const cek = hmac(prk, Buffer.from('Content-Encoding: aes128gcm\0\x01')).subarray(0, 16);
  const nonce = hmac(prk, Buffer.from('Content-Encoding: nonce\0\x01')).subarray(0, 12);
  const c = crypto.createCipheriv('aes-128-gcm', cek, nonce);
  const body = Buffer.concat([c.update(Buffer.concat([Buffer.from(payload), Buffer.from([2])])), c.final(), c.getAuthTag()]);
  const head = Buffer.alloc(21);
  salt.copy(head, 0);
  head.writeUInt32BE(4096, 16);
  head[20] = asPub.length;
  return Buffer.concat([head, asPub, body]);
}

// RFC 8292: a short-lived signed token that proves the push comes from this server.
function vapid(endpoint, k, subject, now = Date.now()) {
  const part = (o) => b64u(JSON.stringify(o));
  const data = `${part({ typ: 'JWT', alg: 'ES256' })}.${part({ aud: new URL(endpoint).origin, exp: Math.floor(now / 1000) + 12 * 3600, sub: subject })}`;
  const sig = crypto.sign('sha256', Buffer.from(data), { key: k.privateKey, dsaEncoding: 'ieee-p1363' });
  return `vapid t=${data}.${b64u(sig)}, k=${b64u(k.publicRaw)}`;
}

async function send(sub, payload, k, subject) {
  const r = await fetch(sub.endpoint, {
    method: 'POST',
    headers: { TTL: '3600', Urgency: 'high', 'Content-Encoding': 'aes128gcm', 'Content-Type': 'application/octet-stream', Authorization: vapid(sub.endpoint, k, subject) },
    body: encrypt(sub.p256dh, sub.auth, JSON.stringify(payload)),
  });
  return r.status;
}

module.exports = { keys, encrypt, vapid, send, b64u };
