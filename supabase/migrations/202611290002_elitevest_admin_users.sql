-- Admin-only directory of all EliteVest accounts.
CREATE OR REPLACE FUNCTION public.ev_admin_list_users()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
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
    SELECT u.id AS user_id,
           u.email,
           coalesce(p.full_name, u.raw_user_meta_data->>'full_name', '') AS full_name,
           coalesce(p.username, u.raw_user_meta_data->>'username', '') AS username,
           coalesce(p.phone, u.raw_user_meta_data->>'phone', '') AS phone,
           CASE WHEN lower(coalesce(p.account_status, 'inactive')) = 'active'
                THEN 'active' ELSE 'inactive' END AS account_status,
           u.created_at,
           u.last_sign_in_at
    FROM auth.users u
    LEFT JOIN public.ev_profiles p ON p.user_id = u.id
  ) x;
  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.ev_admin_list_users() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ev_admin_list_users() TO authenticated;
