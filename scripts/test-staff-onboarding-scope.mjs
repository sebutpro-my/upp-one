import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import vm from 'node:vm';

const file = process.argv[2];
if (!file) throw Error('Pass index.ts path');
const source = readFileSync(file, 'utf8');
const importLine = 'import { createClient } from "npm:@supabase/supabase-js@2.49.4";';
assert(source.includes(importLine));
const js = stripTypeScriptTypes(source.replace(importLine,
    'const createClient = globalThis.mockCreateClient;'), { mode: 'strip' });
const scope = {
  login_email: 'head-candidate@example.invalid',
  full_name: 'Synthetic Head Candidate',
  position_code: 'ppp',
  role_code: 'management',
};
const actor = '11111111-1111-4111-8111-111111111111';
const session = '22222222-2222-4222-8222-222222222222';
const request = '33333333-3333-4333-8333-333333333333';
const origin = 'https://sebutpro-my.github.io';
const url = 'https://cygghggbaeeasvdwpplf.supabase.co';
const env = {
  SUPABASE_URL: url, SUPABASE_ANON_KEY: 'mock-anon',
  SUPABASE_SERVICE_ROLE_KEY: 'mock-service',
  UPP_PRODUCTION_STAFF_ONBOARDING_ENABLED: 'true',
  UPP_PRODUCTION_STAFF_ONBOARDING_SCOPE: JSON.stringify(scope),
};
const jwt = (override = {}) => 'x.' + Buffer.from(JSON.stringify({
  sub: actor, role: 'authenticated', session_id: session,
  amr: [{ method: 'password' }], ...override,
})).toString('base64url') + '.x';
const payload = (operation, override = {}) => ({
  operation, request_id: request, login_email: scope.login_email,
  role_code: scope.role_code,
  profile: { full_name: scope.full_name, position_code: scope.position_code },
  ...override,
});
function runtime(overrides = {}, options = {}) {
  const vars = { ...env, ...overrides };
  let handler;
  const calls = [];
  const mockCreateClient = (_url, key) => {
    if (key === 'mock-anon') return {
      auth: { getUser: async () => options.invalidAuth
        ? { data: {}, error: new Error('denied') }
        : { data: { user: { id: actor } }, error: null } },
      rpc: async (name, args) => {
        calls.push({name,args});
        if (name === 'authorize_account_operation')
          return { data: options.authorized !== false, error: null };
        if (name === 'reserve_staff_registration')
          return { data: 'completed', error: null };
        throw Error('Unexpected anon RPC: ' + name);
      },
    };
    if (key === 'mock-service') return {
      rpc: async (name, args) => {
        calls.push({name,args});
        if (name === 'get_staff_registration_state')
          return options.noOwnership ? { data: null, error: Error('no ownership') }
            : { data: { status: 'completed' }, error: null };
        throw Error('Unexpected service RPC: ' + name);
      },
      auth: { admin: {
        inviteUserByEmail: async () => { throw Error('NO real invitation permitted in test'); },
      } },
    };
    throw Error('Unexpected client key');
  };
  const context = vm.createContext({
    Request, Response, Headers, TextEncoder, TextDecoder,
    setTimeout, clearTimeout, AbortSignal, atob, crypto,
    console: { warn: () => {} }, mockCreateClient,
    Deno: { env: { get: key => vars[key] }, serve: cb => { handler = cb; } },
    fetch: () => { throw Error('Network forbidden in mock'); },
  });
  vm.runInContext(js, context);
  assert.equal(typeof handler, 'function');
  async function invoke(body, token = jwt(), from = origin) {
    const response = await handler(new Request(url + '/functions/mock', {
      method: 'POST', headers: {
        'content-type': 'application/json', authorization: 'Bearer ' + token, origin: from,
      },
      body: JSON.stringify(body),
    }));
    return { status: response.status, ...(await response.json()) };
  }
  return {invoke,calls,setEnv:(key,value)=>{vars[key]=value;}};
}
let count = 0;
async function test(name, run) {
  await run();
  console.log('PASS', ++count, name);
}
async function gateDisabled(overrides) {
  const r = runtime(overrides);
  const gate = await r.invoke({operation:'check_access'});
  assert.equal(gate.status,200);
  assert.equal(gate.version,'1.0-ONBOARDING-PRODUCTION-R2');
  assert.equal(gate.account_mutations_enabled,false);
  assert.equal((await r.invoke(payload('register_staff'))).code,'REGISTRATION_DISABLED');
  assert(!r.calls.some(c => c.name === 'reserve_staff_registration'));
}
await test('gate false: valid scope cannot write', () => gateDisabled({
  UPP_PRODUCTION_STAFF_ONBOARDING_ENABLED:'false',
}));
await test('absence of R2 scope; R1 email secret cannot arm', () => gateDisabled({
  UPP_PRODUCTION_STAFF_ONBOARDING_SCOPE:undefined,
  UPP_PRODUCTION_STAFF_ONBOARDING_EMAIL:scope.login_email,
}));
await test('malformed JSON scope fails closed', () => gateDisabled({
  UPP_PRODUCTION_STAFF_ONBOARDING_SCOPE:'{',
}));
await test('extra or missing scope fields fail closed', async () => {
  await gateDisabled({UPP_PRODUCTION_STAFF_ONBOARDING_SCOPE: JSON.stringify({...scope,extra:true})});
  const {role_code,...rest}=scope;
  await gateDisabled({UPP_PRODUCTION_STAFF_ONBOARDING_SCOPE:JSON.stringify(rest)});
});
await test('protected roles rejected even in config', async () => {
  for (const role_code of ['unit_head','system_admin']) {
    await gateDisabled({UPP_PRODUCTION_STAFF_ONBOARDING_SCOPE:JSON.stringify({...scope,role_code})});
  }
});
await test('invalid email, position, name and wrong value types fail closed', async () => {
  for (const override of [{login_email:'bad'}, {position_code:'invalid'}, {full_name:'   '}, {role_code:123}]) {
    await gateDisabled({UPP_PRODUCTION_STAFF_ONBOARDING_SCOPE:JSON.stringify({...scope,...override})});
  }
});
await test('missing service key fails closed', () => gateDisabled({SUPABASE_SERVICE_ROLE_KEY:''}));
await test('wrong Production URL rejected', async () => {
  const r=runtime({SUPABASE_URL:'https://edatmaiyrzarikmctyzn.supabase.co'});
  assert.equal((await r.invoke({operation:'check_access'})).code,'SERVICE_UNAVAILABLE');
  assert.equal(r.calls.length,0);
});
await test('approved exact scope validates; no reservation on validation', async () => {
  const r=runtime();
  assert.equal((await r.invoke({operation:'check_access'})).account_mutations_enabled,true);
  const x=await r.invoke(payload('validate_registration'));
  assert.equal(x.code,'REGISTRATION_DATA_VALID');
  assert.equal(x.account_mutations_enabled,true);
  assert.equal(x.request_id,request);
  assert(!r.calls.some(c => c.name === 'reserve_staff_registration'));
});
for (const [name,override] of [
  ['wrong email',{login_email:'pic@example.invalid'}],
  ['wrong name',{profile:{full_name:'Other Person',position_code:'ppp'}}],
  ['wrong position',{profile:{full_name:scope.full_name,position_code:'pj'}}],
  ['wrong ordinary role',{role_code:'technical_officer'}],
]) {
  await test(name+' rejected at both stages, no reservation', async () => {
    const r=runtime();
    for(const op of ['validate_registration','register_staff']) {
      const x=await r.invoke(payload(op,override));
      assert.equal(x.status,403); assert.equal(x.code,'PRODUCTION_SCOPE_DENIED');
    }
    assert(!r.calls.some(c=>c.name==='reserve_staff_registration'));
  });
}
await test('protected roles rejected in direct write payload', async () => {
  const r=runtime();
  for(const role_code of ['unit_head','system_admin']) {
    const x=await r.invoke(payload('register_staff',{role_code}));
    assert.equal(x.code,'INVALID_REGISTRATION_DATA');
  }
  assert(!r.calls.some(c=>c.name==='reserve_staff_registration'));
});
await test('direct registration accepts only exact scope and passes canonical values to reserve', async () => {
  const r=runtime();
  const x=await r.invoke(payload('register_staff',{login_email:scope.login_email.toUpperCase()}));
  assert.equal(x.code,'REGISTRATION_COMPLETED');
  const c=r.calls.find(c=>c.name==='reserve_staff_registration');
  assert(c);
  assert.equal(c.args.p_login_email,scope.login_email);
  assert.equal(c.args.p_role_code,'management');
  assert.equal(c.args.p_profile.position_code,'ppp');
  assert.equal(c.args.p_profile.full_name,scope.full_name);
});
await test('rotated config invalidates prior approved request scope', async () => {
  const r=runtime({UPP_PRODUCTION_STAFF_ONBOARDING_SCOPE:JSON.stringify({...scope,login_email:'test+next@example.invalid'})});
  assert.equal((await r.invoke(payload('register_staff'))).code,'PRODUCTION_SCOPE_DENIED');
  assert(!r.calls.some(c=>c.name==='reserve_staff_registration'));
});
await test('gate closure between validation and write blocks a previously verified payload', async () => {
  const r=runtime();
  assert.equal((await r.invoke(payload('validate_registration'))).account_mutations_enabled,true);
  r.setEnv('UPP_PRODUCTION_STAFF_ONBOARDING_ENABLED','false');
  assert.equal((await r.invoke(payload('register_staff'))).code,'REGISTRATION_DISABLED');
  assert(!r.calls.some(c=>c.name==='reserve_staff_registration'));
});
await test('closed gate still allows owned read-only status', async () => {
  const r=runtime({UPP_PRODUCTION_STAFF_ONBOARDING_ENABLED:'false'});
  const x=await r.invoke({operation:'registration_status',request_id:request});
  assert.equal(x.code,'REGISTRATION_STATUS');
  assert.equal(x.status,'completed'); // response JSON status is registration state
  const c=r.calls.find(c=>c.name==='get_staff_registration_state');
  assert(c);
  assert.equal(c.args.p_actor_user_id,actor);
  assert.equal(c.args.p_actor_session_id,session);
  assert(!r.calls.some(c=>c.name==='reserve_staff_registration'));
});
await test('non-owner status fails closed', async () => {
  const r=runtime({UPP_PRODUCTION_STAFF_ONBOARDING_ENABLED:'false'},{noOwnership:true});
  assert.equal((await r.invoke({operation:'registration_status',request_id:request})).code,'OPERATION_UNAVAILABLE');
});
await test('unauthorized actor and non-password session denied', async () => {
  const r=runtime({}, {authorized:false});
  assert.equal((await r.invoke(payload('register_staff'))).code,'ACCESS_DENIED');
  const s=runtime();
  assert.equal((await s.invoke(payload('register_staff'),jwt({amr:[{method:'otp'}]}))).code,'PASSWORD_SESSION_REQUIRED');
  assert(!s.calls.some(c=>c.name==='reserve_staff_registration'));
});
await test('wrong origin denied before calls', async () => {
  const r=runtime();
  assert.equal((await r.invoke(payload('register_staff'),jwt(),'https://example.invalid')).code,'ORIGIN_DENIED');
  assert.equal(r.calls.length,0);
});
console.log('TOTAL PASS:',count);
