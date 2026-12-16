import { createClient } from 'npm:@supabase/supabase-js@2'
import { SignJWT, importPKCS8 } from 'npm:jose@5'

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { 'content-type': 'application/json' },
})
const ADMIN_PACKAGE = 'com.moehe.checklists.checklist_admin'

async function googleAccessToken(sa: { client_email: string; private_key: string }) {
  const now = Math.floor(Date.now() / 1000)
  const key = await importPKCS8(sa.private_key, 'RS256')
  const assertion = await new SignJWT({
    scope: 'https://www.googleapis.com/auth/androidpublisher',
  })
    .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
    .setIssuer(sa.client_email).setSubject(sa.client_email)
    .setAudience('https://oauth2.googleapis.com/token')
    .setIssuedAt(now).setExpirationTime(now + 3600).sign(key)
  const form = new URLSearchParams({
    grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion,
  })
  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: form,
  })
  if (!response.ok) throw new Error(`google_oauth_${response.status}`)
  return (await response.json()).access_token as string
}

async function sha256(value: string) {
  const bytes = await crypto.subtle.digest(
    'SHA-256', new TextEncoder().encode(value),
  )
  return Array.from(new Uint8Array(bytes))
    .map((b) => b.toString(16).padStart(2, '0')).join('')
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'method_not_allowed' }, 405)
  const auth = req.headers.get('authorization') ?? ''
  const url = Deno.env.get('SUPABASE_URL')!
  const anon = Deno.env.get('SUPABASE_ANON_KEY')!
  const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
  const userClient = createClient(url, anon, {
    global: { headers: { Authorization: auth } },
  })
  const { data: { user } } = await userClient.auth.getUser()
  if (!user) return json({ error: 'unauthorized' }, 401)

  const body = await req.json().catch(() => ({}))
  const productId = String(body.product_id ?? '').trim()
  const purchaseToken = String(body.purchase_token ?? '').trim()
  const packageName = String(body.package_name ?? '').trim()
  const organizationId = String(body.organization_id ?? '').trim()
  if (!productId || !purchaseToken || !organizationId || packageName !== ADMIN_PACKAGE) {
    return json({ error: 'invalid_purchase_data' }, 400)
  }

  const admin = createClient(url, service)
  const { data: profile } = await admin.from('profiles')
    .select('home_organization_id,is_active,approval_status')
    .eq('id', user.id).single()
  if (!profile?.is_active || profile.approval_status !== 'approved') {
    return json({ error: 'active_profile_required' }, 403)
  }
  const { data: owner } = await admin.from('platform_owners')
    .select('user_id').eq('user_id', user.id).maybeSingle()
  const isOwner = owner?.user_id === user.id
  if (!isOwner && profile.home_organization_id !== organizationId) {
    return json({ error: 'organization_access_required' }, 403)
  }

  const { data: libraryTemplate } = await admin
    .from('checklist_library_templates')
    .select('id,access_model,google_play_product_id,is_published')
    .eq('google_play_product_id', productId).eq('is_published', true)
    .maybeSingle()
  if (!libraryTemplate || libraryTemplate.access_model !== 'premium') {
    return json({ error: 'library_product_not_found' }, 404)
  }

  const raw = Deno.env.get('GOOGLE_PLAY_SERVICE_ACCOUNT_JSON') ?? ''
  if (!raw) return json({ error: 'play_verification_not_configured' }, 503)

  try {
    const token = await googleAccessToken(JSON.parse(raw))
    const endpoint = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(packageName)}/purchases/productsv2/tokens/${encodeURIComponent(purchaseToken)}`
    const playResponse = await fetch(endpoint, {
      headers: { authorization: `Bearer ${token}` },
    })
    if (!playResponse.ok) {
      return json({ error: 'play_verification_failed' }, 422)
    }
    const play = await playResponse.json()
    if (play.purchaseStateContext?.purchaseState !== 'PURCHASED') {
      return json({
        error: 'purchase_not_completed',
        purchase_state: play.purchaseStateContext?.purchaseState ?? 'UNKNOWN',
      }, 422)
    }
    const line = play.productLineItem?.find(
      (item: { productId?: string }) => item.productId === productId,
    )
    if (!line) return json({ error: 'product_mismatch' }, 422)

    const tokenHash = await sha256(purchaseToken)
    const purchasedAt = play.purchaseCompletionTime ?? new Date().toISOString()
    const { error: grantError } = await admin
      .from('organization_library_purchases')
      .upsert({
        organization_id: organizationId,
        library_template_id: libraryTemplate.id,
        google_play_product_id: productId,
        purchase_token_hash: tokenHash,
        order_id: play.orderId ?? null,
        purchase_state: 'purchased',
        purchased_by: user.id,
        purchased_at: purchasedAt,
        verified_at: new Date().toISOString(),
      }, { onConflict: 'organization_id,library_template_id' })
    if (grantError) throw grantError

    let acknowledgedByBackend =
      play.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED'
    if (!acknowledgedByBackend) {
      const ackEndpoint = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(packageName)}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}:acknowledge`
      const ackResponse = await fetch(ackEndpoint, {
        method: 'POST',
        headers: {
          authorization: `Bearer ${token}`,
          'content-type': 'application/json',
        },
        body: '{}',
      })
      acknowledgedByBackend = ackResponse.ok
      if (!ackResponse.ok) {
        console.error('library purchase acknowledgement failed', ackResponse.status)
      }
    }

    return json({
      verified: true,
      library_template_id: libraryTemplate.id,
      product_id: productId,
      organization_id: organizationId,
      acknowledged_by_backend: acknowledgedByBackend,
    })
  } catch (error) {
    console.error('library purchase verification failed', error)
    return json({ error: 'verification_internal_error' }, 500)
  }
})
