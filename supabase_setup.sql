-- VÉRON setup. Run once in Supabase SQL Editor.
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS category text NOT NULL DEFAULT 'Tops', ADD COLUMN IF NOT EXISTS stock_quantity integer NOT NULL DEFAULT 0;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS is_admin boolean NOT NULL DEFAULT false;
CREATE OR REPLACE FUNCTION public.handle_new_user() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$ BEGIN INSERT INTO public.profiles(id,full_name,phone) VALUES(NEW.id,COALESCE(NEW.raw_user_meta_data->>'full_name',''),NULLIF(NEW.raw_user_meta_data->>'phone','')) ON CONFLICT(id) DO NOTHING; RETURN NEW; END; $$;
DROP TRIGGER IF EXISTS on_auth_user_created_veron ON auth.users;
CREATE TRIGGER on_auth_user_created_veron AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY; ALTER TABLE public.products ENABLE ROW LEVEL SECURITY; ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY; ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
CREATE OR REPLACE FUNCTION public.is_veron_admin() RETURNS boolean
LANGUAGE sql SECURITY DEFINER SET search_path=public STABLE AS $$
 SELECT EXISTS(SELECT 1 FROM public.profiles WHERE id=auth.uid() AND is_admin=true);
$$;
REVOKE ALL ON FUNCTION public.is_veron_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_veron_admin() TO authenticated;
DROP POLICY IF EXISTS "VÉRON read own profile" ON public.profiles; CREATE POLICY "VÉRON read own profile" ON public.profiles FOR SELECT TO authenticated USING(id=auth.uid() OR public.is_veron_admin());
DROP POLICY IF EXISTS "VÉRON update own profile" ON public.profiles; CREATE POLICY "VÉRON update own profile" ON public.profiles FOR UPDATE TO authenticated USING(id=auth.uid()) WITH CHECK(id=auth.uid());
DROP POLICY IF EXISTS "VÉRON admin manage products" ON public.products; CREATE POLICY "VÉRON admin manage products" ON public.products FOR ALL TO authenticated USING(public.is_veron_admin()) WITH CHECK(public.is_veron_admin());
DROP POLICY IF EXISTS "VÉRON read own orders" ON public.orders; CREATE POLICY "VÉRON read own orders" ON public.orders FOR SELECT TO authenticated USING(customer_id=auth.uid() OR public.is_veron_admin());
DROP POLICY IF EXISTS "VÉRON admin update orders" ON public.orders; CREATE POLICY "VÉRON admin update orders" ON public.orders FOR UPDATE TO authenticated USING(public.is_veron_admin()) WITH CHECK(public.is_veron_admin());
DROP POLICY IF EXISTS "VÉRON read own order items" ON public.order_items; CREATE POLICY "VÉRON read own order items" ON public.order_items FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.orders o WHERE o.id=order_id AND (o.customer_id=auth.uid() OR public.is_veron_admin())));
CREATE OR REPLACE FUNCTION public.place_order(p_items jsonb,p_shipping_name text,p_shipping_phone text,p_shipping_address text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE u uuid:=auth.uid(); oid uuid; it jsonb; prod public.products%ROWTYPE; q integer; sz text; total numeric:=0; rec record;
BEGIN
 IF u IS NULL THEN RAISE EXCEPTION 'Sign in first.'; END IF;
 IF COALESCE(trim(p_shipping_name),'')='' OR COALESCE(trim(p_shipping_phone),'')='' OR COALESCE(trim(p_shipping_address),'')='' THEN RAISE EXCEPTION 'Shipping details are required.'; END IF;
 IF jsonb_typeof(p_items)<>'array' OR jsonb_array_length(p_items)=0 THEN RAISE EXCEPTION 'Bag is empty.'; END IF;
 INSERT INTO public.profiles(id) VALUES(u) ON CONFLICT(id) DO NOTHING;
 -- Lock and validate aggregate stock per product, including multiple sizes of the same item.
 FOR rec IN SELECT (value->>'product_id')::uuid AS product_id, SUM((value->>'quantity')::integer)::integer AS qty
            FROM jsonb_array_elements(p_items) AS a(value) GROUP BY (value->>'product_id')::uuid ORDER BY (value->>'product_id')::uuid LOOP
   IF rec.qty<1 OR rec.qty>100 THEN RAISE EXCEPTION 'Invalid quantity.'; END IF;
   SELECT * INTO prod FROM public.products WHERE id=rec.product_id AND is_active=true FOR UPDATE;
   IF NOT FOUND THEN RAISE EXCEPTION 'A product is unavailable.'; END IF;
   IF prod.stock_quantity<rec.qty THEN RAISE EXCEPTION 'Insufficient stock for %.',prod.name; END IF;
 END LOOP;
 -- Validate sizes and derive total exclusively from database prices.
 FOR it IN SELECT value FROM jsonb_array_elements(p_items) LOOP
   q:=(it->>'quantity')::integer; sz:=COALESCE(it->>'size','One Size');
   IF q<1 OR q>20 THEN RAISE EXCEPTION 'Invalid item quantity.'; END IF;
   SELECT * INTO prod FROM public.products WHERE id=(it->>'product_id')::uuid AND is_active=true;
   IF prod.sizes IS NOT NULL AND cardinality(prod.sizes)>0 AND NOT(sz=ANY(prod.sizes)) THEN RAISE EXCEPTION 'Selected size unavailable for %.',prod.name; END IF;
   total:=total+prod.price*q;
 END LOOP;
 INSERT INTO public.orders(customer_id,status,total_amount,shipping_name,shipping_phone,shipping_address)
 VALUES(u,'pending',total,trim(p_shipping_name),trim(p_shipping_phone),trim(p_shipping_address)) RETURNING id INTO oid;
 FOR it IN SELECT value FROM jsonb_array_elements(p_items) LOOP
   q:=(it->>'quantity')::integer; sz:=COALESCE(it->>'size','One Size');
   SELECT * INTO prod FROM public.products WHERE id=(it->>'product_id')::uuid AND is_active=true;
   INSERT INTO public.order_items(order_id,product_id,product_name,size,quantity,unit_price)
   VALUES(oid,prod.id,prod.name,sz,q,prod.price);
 END LOOP;
 FOR rec IN SELECT (value->>'product_id')::uuid AS product_id, SUM((value->>'quantity')::integer)::integer AS qty
            FROM jsonb_array_elements(p_items) AS a(value) GROUP BY (value->>'product_id')::uuid LOOP
   UPDATE public.products SET stock_quantity=stock_quantity-rec.qty WHERE id=rec.product_id;
 END LOOP;
 RETURN oid;
END; $$;
REVOKE ALL ON FUNCTION public.place_order(jsonb,text,text,text) FROM PUBLIC; GRANT EXECUTE ON FUNCTION public.place_order(jsonb,text,text,text) TO authenticated;
-- After creating your owner account, run separately with the correct email:
-- UPDATE public.profiles SET is_admin=true WHERE id=(SELECT id FROM auth.users WHERE email='OWNER_EMAIL_HERE');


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
