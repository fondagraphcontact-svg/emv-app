// Remplit la fiche App Store en BROUILLON (textes, captures, build). Ne soumet rien à Apple.
import { createSign, createHash } from 'node:crypto'
import { readFileSync, readdirSync } from 'node:fs'
const { APP_STORE_CONNECT_ISSUER_ID: iss, APP_STORE_CONNECT_KEY_IDENTIFIER: kid, APP_STORE_CONNECT_PRIVATE_KEY: raw } = process.env
if (!iss || !kid || !raw) throw new Error('Accès App Store Connect absent')
// La clé peut arriver sur une ligne, avec des \\n écrits, ou comme chemin de fichier : on la remet en PEM, sans l'afficher
const txt = raw.startsWith('@file:') ? readFileSync(raw.slice(6), 'utf8') : raw.startsWith('@env:') ? process.env[raw.slice(5)] : raw.startsWith('/') && raw.endsWith('.p8') ? readFileSync(raw, 'utf8') : raw
const body = txt.replace(/\\n/g, '\n').replace(/-----[^-]+-----/g, '').replace(/[^A-Za-z0-9+/=]/g, '')
const key = `-----BEGIN PRIVATE KEY-----\n${body.match(/.{1,64}/g).join('\n')}\n-----END PRIVATE KEY-----\n`
const F = JSON.parse(readFileSync('fiche-app-store/fiche.json', 'utf8')), LOC = 'fr-FR'
const b64 = o => Buffer.from(JSON.stringify(o)).toString('base64url')
let tok, tokT = 0
const jwt = () => {
  const t = Math.floor(Date.now() / 1000)
  if (tok && t - tokT < 600) return tok
  const p = b64({ alg: 'ES256', kid, typ: 'JWT' }) + '.' + b64({ iss, iat: t, exp: t + 1100, aud: 'appstoreconnect-v1' })
  tokT = t
  return tok = p + '.' + createSign('SHA256').update(p).sign({ key, dsaEncoding: 'ieee-p1363' }, 'base64url')
}
async function api(method, path, body) {
  const r = await fetch('https://api.appstoreconnect.apple.com/' + (/^v\d\//.test(path) ? '' : 'v1/') + path, { method, headers: { Authorization: 'Bearer ' + jwt(), 'Content-Type': 'application/json' }, body: body && JSON.stringify(body) })
  const t = await r.text()
  if (!r.ok) throw new Error(`${method} ${path.split('?')[0]} : ${r.status} ` + (JSON.parse(t || '{}').errors || []).map(e => e.detail || e.title).join(' | '))
  return t ? JSON.parse(t) : {}
}
let bad = 0
const step = async (n, f) => { try { console.log('OK    ' + n + ' ' + ((await f()) ?? '')) } catch (e) { bad++; console.log('ECHEC ' + n + ' : ' + e.message) } }
const patch = (type, id, attributes, relationships) => api('PATCH', `${type}/${id}`, { data: { type, id, attributes, relationships } })

const app = (await api('GET', `apps?filter[bundleId]=${F.bundleId}`)).data[0]
const vers = (await api('GET', `apps/${app.id}/appStoreVersions?filter[platform]=IOS`)).data
const v = vers.find(x => ['PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED'].includes(x.attributes.appStoreState))
if (!v) throw new Error('Aucune version modifiable')
const want = F.version

await step('version, droits, publication manuelle', async () => { await patch('appStoreVersions', v.id, { versionString: want, copyright: F.copyright, releaseType: 'MANUAL' }); return want })
let loc = (await api('GET', `appStoreVersions/${v.id}/appStoreVersionLocalizations`)).data.find(l => l.attributes.locale == LOC)
await step('description, mots-clés, texte promotionnel', () => patch('appStoreVersionLocalizations', loc.id, { description: F.description, keywords: F.keywords, promotionalText: F.promotionalText, ...(F.supportUrl ? { supportUrl: F.supportUrl } : {}) }).then(() => ''))
const info = (await api('GET', `apps/${app.id}/appInfos`)).data.find(i => i.attributes.appStoreState != 'READY_FOR_SALE')
await step('nom et sous-titre', async () => { const l = (await api('GET', `appInfos/${info.id}/appInfoLocalizations`)).data.find(l => l.attributes.locale == LOC); await patch('appInfoLocalizations', l.id, { name: F.name, subtitle: F.subtitle, ...(F.privacyPolicyUrl ? { privacyPolicyUrl: F.privacyPolicyUrl } : {}) }) })
const cat = id => ({ data: { type: 'appCategories', id } })
await step('catégories', () => patch('appInfos', info.id, undefined, { primaryCategory: cat(F.primaryCategory), secondaryCategory: cat(F.secondaryCategory) }).then(() => ''))
await step('note pour la validation', async () => {
  const d = await api('GET', `appStoreVersions/${v.id}/appStoreReviewDetail`).catch(() => ({}))
  // Coordonnées : celles déjà saisies par Mohamed pour son autre app, jamais affichées ici
  const ref = (await api('GET', 'apps?filter[bundleId]=com.lacriquedesloutres.jeu')).data[0]
  const rv = (await api('GET', `apps/${ref.id}/appStoreVersions?filter[platform]=IOS&limit=1`)).data[0]
  const { contactFirstName, contactLastName, contactPhone, contactEmail } = (await api('GET', `appStoreVersions/${rv.id}/appStoreReviewDetail`)).data.attributes
  const qui = { contactFirstName, contactLastName, contactPhone, contactEmail }
  if (d.data) await patch('appStoreReviewDetails', d.data.id, { notes: F.reviewNotes, demoAccountRequired: false, ...qui })
  else await api('POST', 'appStoreReviewDetails', { data: { type: 'appStoreReviewDetails', attributes: { notes: F.reviewNotes, demoAccountRequired: false, ...qui }, relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: v.id } } } } })
})
await step('build', async () => {
  const b = (await api('GET', `builds?filter[app]=${app.id}&filter[processingState]=VALID&sort=-uploadedDate&limit=1`)).data[0]
  await api('PATCH', `appStoreVersions/${v.id}/relationships/build`, { data: { type: 'builds', id: b.id } }); return b.attributes.version
})
for (const [dir, type] of [['67', 'APP_IPHONE_67'], ['61', 'APP_IPHONE_61']]) await step('captures ' + type, async () => {
  const sets = (await api('GET', `appStoreVersionLocalizations/${loc.id}/appScreenshotSets`)).data
  const old = sets.find(s => s.attributes.screenshotDisplayType == type)
  if (old && !process.env.REFAIRE_CAPTURES) { // déjà en ligne et identiques : on n'y touche pas
    const cur = (await api('GET', `appScreenshotSets/${old.id}/appScreenshots`)).data.map(x => x.attributes)
    const sums = readdirSync(`fiche-app-store/captures/${dir}`).filter(f => f.endsWith('.png')).sort().map(f => createHash('md5').update(readFileSync(`fiche-app-store/captures/${dir}/${f}`)).digest('hex'))
    if (cur.length == sums.length && cur.every((c, i) => c.sourceFileChecksum == sums[i] && c.assetDeliveryState?.state == 'COMPLETE')) return 'inchangées'
  }
  if (old) await api('DELETE', `appScreenshotSets/${old.id}`)
  const set = (await api('POST', 'appScreenshotSets', { data: { type: 'appScreenshotSets', attributes: { screenshotDisplayType: type }, relationships: { appStoreVersionLocalization: { data: { type: 'appStoreVersionLocalizations', id: loc.id } } } } })).data
  const files = readdirSync(`fiche-app-store/captures/${dir}`).filter(f => f.endsWith('.png')).sort()
  for (const f of files) {
    const buf = readFileSync(`fiche-app-store/captures/${dir}/${f}`)
    const s = (await api('POST', 'appScreenshots', { data: { type: 'appScreenshots', attributes: { fileName: f, fileSize: buf.length }, relationships: { appScreenshotSet: { data: { type: 'appScreenshotSets', id: set.id } } } } })).data
    for (const o of s.attributes.uploadOperations) {
      const r = await fetch(o.url, { method: o.method, headers: Object.fromEntries(o.requestHeaders.map(h => [h.name, h.value])), body: buf.subarray(o.offset, o.offset + o.length) })
      if (!r.ok) throw new Error(f + ' : envoi ' + r.status)
    }
    await patch('appScreenshots', s.id, { uploaded: true, sourceFileChecksum: createHash('md5').update(buf).digest('hex') })
  }
  await new Promise(r => setTimeout(r, 20000))
  const st = (await api('GET', `appScreenshotSets/${set.id}/appScreenshots`)).data.map(x => x.attributes.assetDeliveryState?.state)
  if (st.includes('FAILED')) throw new Error('refusées : ' + st.join(', '))
  return st.length + ' (' + [...new Set(st)].join(', ') + ')'
})
// Aucun contenu sensible, aucune pub, aucun achat, aucun échange entre utilisateurs
await step('âge conseillé', async () => {
  const d = (await api('GET', `appInfos/${info.id}/ageRatingDeclaration`)).data, A = d.attributes
  const none = ['alcoholTobaccoOrDrugUseOrReferences', 'contests', 'gamblingSimulated', 'gunsOrOtherWeapons', 'medicalOrTreatmentInformation', 'profanityOrCrudeHumor', 'sexualContentGraphicAndNudity', 'sexualContentOrNudity', 'horrorOrFearThemes', 'matureOrSuggestiveThemes', 'violenceCartoonOrFantasy', 'violenceRealisticProlongedGraphicOrSadistic', 'violenceRealistic']
  const non = ['advertising', 'ageAssurance', 'gambling', 'healthOrWellnessTopics', 'lootBox', 'messagingAndChat', 'parentalControls', 'unrestrictedWebAccess', 'userGeneratedContent', 'socialMedia', 'socialMediaAgeRestricted', 'sharedLocation']
  const out = {}
  for (const k of none) if (k in A) out[k] = 'NONE'
  for (const k of non) if (k in A) out[k] = false
  console.log('      champs non remplis : ' + (Object.keys(A).filter(k => !(k in out)).map(k => k + '=' + A[k]).join(', ') || 'aucun'))
  const send = x => patch('ageRatingDeclarations', d.id, { ...out, ...x })
  if ('datingAndRelationships' in A) await send({ datingAndRelationships: 'NONE' }).catch(() => send({ datingAndRelationships: false }))
  else await send({})
  return Object.keys(out).length + ' réponses « non »'
})
await step('droits sur le contenu', () => patch('apps', app.id, { contentRightsDeclaration: F.contentRights }).then(() => ''))
await step('prix gratuit', async () => {
  const pt = (await api('GET', `apps/${app.id}/appPricePoints?filter[territory]=FRA&limit=200`)).data.find(x => +x.attributes.customerPrice == 0)
  await api('POST', 'appPriceSchedules', { data: { type: 'appPriceSchedules', relationships: { app: { data: { type: 'apps', id: app.id } }, baseTerritory: { data: { type: 'territories', id: 'FRA' } }, manualPrices: { data: [{ type: 'appPrices', id: '${prix}' }] } } }, included: [{ type: 'appPrices', id: '${prix}', attributes: { startDate: null }, relationships: { appPricePoint: { data: { type: 'appPricePoints', id: pt.id } } } }] })
})
await step('pays', async () => {
  if (await api('GET', `apps/${app.id}/appAvailabilityV2`).then(r => !!r.data).catch(() => false)) return 'déjà réglés'
  const all = (await api('GET', 'territories?limit=200')).data.map(t => t.id)
  await api('POST', 'v2/appAvailabilities', { data: { type: 'appAvailabilities', attributes: { availableInNewTerritories: true }, relationships: { app: { data: { type: 'apps', id: app.id } }, territoryAvailabilities: { data: all.map(t => ({ type: 'territoryAvailabilities', id: '${' + t + '}' })) } } }, included: all.map(t => ({ type: 'territoryAvailabilities', id: '${' + t + '}', attributes: { available: t != 'CHN' }, relationships: { territory: { data: { type: 'territories', id: t } } } })) })
  return all.length - 1 + ' pays, sans la Chine continentale'
})
console.log(bad ? `\n${bad} étape(s) en échec` : '\nFiche remplie en brouillon. Rien n’a été soumis.')
process.exit(bad ? 1 : 0)
