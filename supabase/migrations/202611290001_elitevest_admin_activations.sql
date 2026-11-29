-- EliteVest admin activation review and role checks.
-- Admin approval must include a PesaJet transaction ID checked against the provider dashboard.
-- This migration never treats a submitted request or a browser redirect as proof of payment.

CREATE OR REPLACE FUNCTION public.ev_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT auth.uid() IS NOT NULL
     AND EXISTS (SELECT 1 FROM public.ev_admins WHERE user_id = auth.uid());
$$;

CREATE OR REPLACE FUNCTION public.ev_admin_list_activations()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id uuid := auth.uid();
  v_result jsonb;
BEGIN
  IF v_admin_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.ev_admins WHERE user_id = v_admin_id
  ) THEN
    RAISE EXCEPTION 'Admin authorization required';
  END IF;

  SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.created_at DESC), '[]'::jsonb)
  INTO v_result
  FROM (
    SELECT o.id AS payment_order_id, o.user_id AS member_id,
           p.name AS package_name, o.amount, o.currency, o.phone_number,
           o.merchant_reference, o.provider_reference, o.provider_transaction_id,
           o.status, o.created_at
    FROM public.ev_payment_orders o
    JOIN public.ev_packages p ON p.id = o.package_id
    ORDER BY o.created_at DESC
    LIMIT 100
  ) x;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.ev_admin_review_activation(
  p_payment_order_id uuid,
  p_approve boolean,
  p_provider_transaction_id text DEFAULT NULL
)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id uuid := auth.uid();
  v_order public.ev_payment_orders%ROWTYPE;
  v_investment_id uuid;
BEGIN
  IF v_admin_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.ev_admins WHERE user_id = v_admin_id
  ) THEN
    RAISE EXCEPTION 'Admin authorization required';
  END IF;
  IF p_payment_order_id IS NULL OR p_approve IS NULL THEN
    RAISE EXCEPTION 'Payment order and decision are required';
  END IF;

  SELECT * INTO v_order
  FROM public.ev_payment_orders
  WHERE id = p_payment_order_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Activation request not found';
  END IF;
  IF v_order.status <> 'pending' THEN
    RAISE EXCEPTION 'Only pending activation requests can be reviewed';
  END IF;

  IF p_approve THEN
    IF length(trim(coalesce(p_provider_transaction_id, ''))) < 4 THEN
      RAISE EXCEPTION 'Enter the PesaJet transaction ID after verifying the payment with the provider';
    END IF;
    -- This existing finalizer checks package amount/status and is idempotent.
    v_investment_id := public.ev_finalize_verified_payment(
      p_payment_order_id, trim(p_provider_transaction_id)
    );
    RETURN 'Payment verified and package activated. Reference: ' || v_investment_id::text;
  END IF;

  UPDATE public.ev_payment_orders
  SET status = 'cancelled', updated_at = now()
  WHERE id = p_payment_order_id AND status = 'pending';
  RETURN 'Activation request cancelled. No package was activated and no refund was processed.';
END;
$$;

REVOKE ALL ON FUNCTION public.ev_is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ev_is_admin() TO authenticated;
REVOKE ALL ON FUNCTION public.ev_admin_list_activations() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ev_admin_list_activations() TO authenticated;
REVOKE ALL ON FUNCTION public.ev_admin_review_activation(uuid, boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ev_admin_review_activation(uuid, boolean, text) TO authenticated;

-- Ensure the configured admin account is registered if it already exists.
INSERT INTO public.ev_admins(user_id)
SELECT id FROM auth.users WHERE lower(email) = lower('worldbridan3@gmail.com')
ON CONFLICT (user_id) DO NOTHING;
