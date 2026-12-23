# EliteVest manual payment and activation checklist

## Customer payment flow
- Customers choose a package and select MTN Mobile Money or Airtel Money.
- The payment instructions show one recipient for both networks:
  - Recipient number: +256 763 971 955 (local format: 0763971955)
  - Recipient name: BRIAN
- Customers send the exact package amount using their own mobile-money app, then submit their payer phone number and transaction reference on EliteVest.
- The request is recorded as pending verification. Submitting a reference does not confirm receipt or activate a package.

## Administrator verification
1. Open the Admin > Activations panel.
2. Check the incoming transaction in the receiving MTN/Airtel wallet independently.
3. Match the amount, network, payer phone and customer transaction reference.
4. Approve only after the funds are actually received; otherwise reject the request.
5. Keep approval restricted to authorized administrators and rely on the server-side `ev_admin_review_activation` RPC for status changes.

## Security and operational checks
- The customer submission uses the Supabase RPC `ev_create_manual_activation_request`; do not accept payment status or package activation directly from browser input.
- Keep Row Level Security enabled. Users must not be able to edit payment status, balances, package activations, commissions or withdrawal status directly.
- Never request or store a customer's mobile-money PIN or one-time code.
- Do not describe a submitted transaction reference as proof of settlement.
- Test a pending request, duplicate reference handling, admin approval, admin rejection and unauthorized access before accepting live customer payments.

## Deployment note
The frontend is hosted from the GitHub repository. Supabase RPC functions and database migrations are deployed separately; changing `index.html` does not deploy database changes.
