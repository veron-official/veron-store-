-- VÉRON: repair admin table privileges and RLS policies.
-- Run in the Supabase SQL Editor as the project database owner.

GRANT USAGE ON SCHEMA public TO anon, authenticated;

-- Table privileges (GRANTs) are required in addition to RLS policies.
REVOKE ALL ON TABLE public.products FROM anon, authenticated;
GRANT SELECT ON TABLE public.products TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.products TO authenticated;

REVOKE ALL ON TABLE public.orders FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.orders TO authenticated;

ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;

-- Use a tightly scoped SECURITY DEFINER helper to read the admin flag
-- without creating a profiles RLS recursion.
CREATE OR REPLACE FUNCTION public.is_veron_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = (SELECT auth.uid())
      AND is_admin = true
  );
$$;

REVOKE ALL ON FUNCTION public.is_veron_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_veron_admin() TO authenticated;

-- Public visitors can only read active products.
DROP POLICY IF EXISTS "Public can view active products" ON public.products;
CREATE POLICY "Public can view active products"
ON public.products
FOR SELECT
TO anon, authenticated
USING (is_active = true);

-- Admins can manage all products, including inactive products.
DROP POLICY IF EXISTS "VÉRON admin manage products" ON public.products;
CREATE POLICY "VÉRON admin manage products"
ON public.products
FOR ALL
TO authenticated
USING ((SELECT public.is_veron_admin()))
WITH CHECK ((SELECT public.is_veron_admin()));

-- Customers can see only their own orders; admins can manage all orders.
DROP POLICY IF EXISTS "VÉRON read own orders" ON public.orders;
CREATE POLICY "VÉRON read own orders"
ON public.orders
FOR SELECT
TO authenticated
USING (
  customer_id = (SELECT auth.uid())
  OR (SELECT public.is_veron_admin())
);

DROP POLICY IF EXISTS "VÉRON admin update orders" ON public.orders;
DROP POLICY IF EXISTS "VÉRON admin manage orders" ON public.orders;
CREATE POLICY "VÉRON admin manage orders"
ON public.orders
FOR ALL
TO authenticated
USING ((SELECT public.is_veron_admin()))
WITH CHECK ((SELECT public.is_veron_admin()));

-- Keep the customer order-creation RPC as the only customer-facing insert path.
-- Do not grant anon access to orders, and never expose a service-role key in the website.
