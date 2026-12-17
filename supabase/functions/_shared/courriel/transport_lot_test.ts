// H3 (17/12/2026) : l'envoi groupe de Resend, sans reseau.
import { assert, assertEquals } from 'jsr:@std/assert@1'
import type { Envoi } from './entetes.ts'
import { cleDuLot, envoyerEnLotResend, type Fetch } from './transport_lot.ts'

function envoi(i: number): Envoi {
  return { de: 'a@x.test', deNom: 'Academie', repondreA: 'r@x.test', a: `p${i}@x.test`, sujet: `s${i}`,
    html: '<p>x</p>', texte: 'x', idMessage: `id-${i}`, desinscriptionUnClic: i % 2 ? 'https://x.test/u?j=1' : undefined }
}

interface Appel { url: string; init: RequestInit }

Deno.test('800 messages : 8 appels de 100, pas 800 ; un seul appel par lot', async () => {
  const appels: Appel[] = []
  const f: Fetch = (url, init) => {
    appels.push({ url, init })
    const n = JSON.parse(String(init.body)).length
    return Promise.resolve(new Response(JSON.stringify({ data: Array.from({ length: n }, (_, k) => ({ id: `r${appels.length}-${k}` })) }), { status: 200 }))
  }
  const sorties = await envoyerEnLotResend(Array.from({ length: 800 }, (_, i) => envoi(i)), { cle: 'cle', fetch: f })
  assertEquals(appels.length, 8)
  assert(appels.every((a) => a.url === 'https://api.resend.com/emails/batch'))
  assertEquals(sorties.length, 800)
  assert(sorties.every((s) => s.ok && s.id))
  assertEquals(sorties[0].id, 'r1-0')
  assertEquals(sorties[799].id, 'r8-99')
  const h = appels[0].init.headers as Record<string, string>
  assertEquals(h['Authorization'], 'Bearer cle')
  assert(h['Idempotency-Key'].length <= 256 && h['Idempotency-Key'].startsWith('lot-'))
  const corps = JSON.parse(String(appels[0].init.body))
  assertEquals(corps.length, 100)
  assertEquals(corps[1].to, ['p1@x.test'])
  assertEquals(corps[1].headers['List-Unsubscribe'], '<https://x.test/u?j=1>')
  assertEquals(corps[0].headers['List-Unsubscribe'], undefined)
})

Deno.test('la cle d un lot ne depend pas de l ordre, et change avec le contenu', async () => {
  const a = [envoi(1), envoi(2)]
  assertEquals(await cleDuLot(a), await cleDuLot([...a].reverse()))
  assert((await cleDuLot(a)) !== (await cleDuLot([envoi(1), envoi(3)])))
})

Deno.test('un message invalide (422) : le lot est rejoue message par message, seul le fautif echoue', async () => {
  const appels: Appel[] = []
  const f: Fetch = (url, init) => {
    appels.push({ url, init })
    if (url.endsWith('/emails/batch')) return Promise.resolve(new Response(JSON.stringify({ message: 'invalid to' }), { status: 422 }))
    const corps = JSON.parse(String(init.body))
    return Promise.resolve(corps.to[0] === 'p1@x.test'
      ? new Response(JSON.stringify({ message: 'invalid' }), { status: 422 })
      : new Response(JSON.stringify({ id: 'seul-' + corps.to[0] }), { status: 200 }))
  }
  const s = await envoyerEnLotResend([envoi(0), envoi(1), envoi(2)], { cle: 'c', fetch: f })
  assertEquals(s.map((x) => x.ok), [true, false, true])
  assertEquals(s[0].id, 'seul-p0@x.test')
  assert(s[1].erreur!.startsWith('resend 422'))
  assertEquals(appels.length, 4)
  assertEquals((appels[1].init.headers as Record<string, string>)['Idempotency-Key'], 'id-0')
})

Deno.test('panne du fournisseur (500) ou du reseau : tout le lot en echec, rien rejoue message par message', async () => {
  let n = 0
  const f500: Fetch = () => { n++; return Promise.resolve(new Response('{}', { status: 500 })) }
  const s = await envoyerEnLotResend([envoi(0), envoi(1)], { cle: 'c', fetch: f500 })
  assertEquals(s.map((x) => x.ok), [false, false])
  assertEquals(n, 1)
  const fReseau: Fetch = () => Promise.reject(new Error('coupure'))
  const t = await envoyerEnLotResend([envoi(0), envoi(1)], { cle: 'c', fetch: fReseau })
  assert(t.every((x) => !x.ok && x.erreur!.startsWith('reseau')))
  // 429 : limite de debit, on attend, on ne rejoue pas.
  let m = 0
  const f429: Fetch = () => { m++; return Promise.resolve(new Response('{}', { status: 429 })) }
  await envoyerEnLotResend([envoi(0), envoi(1)], { cle: 'c', fetch: f429 })
  assertEquals(m, 1)
})

Deno.test('un seul message : envoi simple avec sa cle d idempotence ; reponse de taille inattendue : echec du lot', async () => {
  const appels: Appel[] = []
  const f: Fetch = (url, init) => { appels.push({ url, init }); return Promise.resolve(new Response(JSON.stringify({ id: 'x1' }), { status: 200 })) }
  const s = await envoyerEnLotResend([envoi(7)], { cle: 'c', fetch: f })
  assertEquals(s, [{ ok: true, id: 'x1' }])
  assertEquals(appels[0].url, 'https://api.resend.com/emails')
  const court: Fetch = () => Promise.resolve(new Response(JSON.stringify({ data: [{ id: 'a' }] }), { status: 200 }))
  const t = await envoyerEnLotResend([envoi(1), envoi(2)], { cle: 'c', fetch: court })
  assert(t.every((x) => !x.ok))
})
