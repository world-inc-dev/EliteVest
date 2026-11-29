-- Display customer-entered MTN/Airtel receipt transaction IDs and usernames in admin activation requests.
CREATE OR REPLACE FUNCTION public.ev_admin_list_activations()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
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
    SELECT
      o.id AS payment_order_id,
      coalesce(nullif(p.username, ''), nullif(p.full_name, ''), 'Unknown user') AS username,
      p.full_name,
      CASE
        WHEN o.provider = 'manual_momo' THEN split_part(o.provider_reference, '-', 2)
        ELSE coalesce(o.provider, '—')
      END AS payment_network,
      CASE
        WHEN o.provider = 'manual_momo'
          THEN substring(o.provider_reference from length('MANUAL-' || split_part(o.provider_reference, '-', 2) || '-') + 1)
        ELSE coalesce(o.provider_reference, '')
      END AS customer_transaction_id,
      o.user_id AS member_id,
      pck.name AS package_name,
      o.amount,
      o.currency,
      o.phone_number,
      o.merchant_reference,
      o.provider_reference,
      o.provider_transaction_id,
      o.status,
      o.created_at
    FROM public.ev_payment_orders o
    JOIN public.ev_packages pck ON pck.id = o.package_id
    LEFT JOIN public.ev_profiles p ON p.user_id = o.user_id
    ORDER BY o.created_at DESC
    LIMIT 100
  ) x;
  RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION public.ev_admin_list_activations() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.ev_admin_list_activations() TO authenticated;
