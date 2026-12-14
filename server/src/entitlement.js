// Décision d'entitlement : fonctions pures (testables sans réseau).
// Référence : états subscriptionsv2 et products de l'API androidpublisher v3.

// États d'abonnement donnant accès. CANCELED = renouvellement coupé mais période
// payée non terminée : accès jusqu'à expiryTime. PAUSED / ON_HOLD / EXPIRED : pas d'accès.
// IN_GRACE_PERIOD : accès maintenu pendant que Google retente le paiement.
const ENTITLED_SUB_STATES = new Set([
  'SUBSCRIPTION_STATE_ACTIVE',
  'SUBSCRIPTION_STATE_IN_GRACE_PERIOD',
  'SUBSCRIPTION_STATE_CANCELED',
]);

/**
 * @param {object} sub  Réponse subscriptionsv2.get
 * @param {string[]} allowedProductIds  ex. ["nova_premium"]
 * @param {string[]} allowedBasePlanIds ex. ["monthly","annual"] (vide = tous acceptés)
 */
export function evaluateSubscription(sub, allowedProductIds, allowedBasePlanIds, nowMs = Date.now()) {
  const lineItems = Array.isArray(sub?.lineItems) ? sub.lineItems : [];
  // Plusieurs lineItems possibles (changement de plan) : on retient celui qui
  // expire le plus tard parmi les produits autorisés.
  const candidates = lineItems
    .filter((li) => allowedProductIds.includes(li.productId))
    .sort((a, b) => Date.parse(b.expiryTime || 0) - Date.parse(a.expiryTime || 0));
  const item = candidates[0] || null;
  const expiresAt = item?.expiryTime || null;
  const basePlanId = item?.offerDetails?.basePlanId || null;
  const state = sub?.subscriptionState || 'SUBSCRIPTION_STATE_UNSPECIFIED';

  let entitled = Boolean(item) && ENTITLED_SUB_STATES.has(state);
  if (entitled && expiresAt && Date.parse(expiresAt) <= nowMs) entitled = false;
  if (entitled && allowedBasePlanIds.length && basePlanId && !allowedBasePlanIds.includes(basePlanId)) {
    entitled = false;
  }

  return {
    entitled,
    productType: 'subscription',
    productId: item?.productId || null,
    basePlanId,
    state,
    expiresAt,
    autoRenewEnabled: item?.autoRenewingPlan?.autoRenewEnabled ?? null,
    acknowledgementPending: sub?.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_PENDING',
    orderId: sub?.latestOrderId || null,
    isTestPurchase: Boolean(sub?.testPurchase),
    obfuscatedAccountId: sub?.externalAccountIdentifiers?.obfuscatedExternalAccountId || null,
  };
}

/**
 * @param {object} purchase Réponse products.get (purchaseState: 0=acheté, 1=annulé/remboursé, 2=en attente)
 */
export function evaluateProduct(purchase, productId, nowMs = Date.now()) {
  const purchaseState = purchase?.purchaseState;
  return {
    entitled: purchaseState === 0,
    productType: 'inapp',
    productId,
    basePlanId: null,
    state: purchaseState === 0 ? 'PURCHASED' : purchaseState === 2 ? 'PENDING' : 'CANCELED',
    // Achat à vie : pas d'expiration. Une révocation (remboursement) arrive via RTDN
    // voidedPurchaseNotification et via purchaseState=1 à la revalidation.
    expiresAt: null,
    autoRenewEnabled: null,
    acknowledgementPending: purchase?.acknowledgementState === 0,
    orderId: purchase?.orderId || null,
    isTestPurchase: purchase?.purchaseType === 0,
    obfuscatedAccountId: null, // non exposé par products.get
    checkedAtMs: nowMs,
  };
}
