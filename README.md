# VÉRON — storefront foundation

A responsive editorial storefront for the VÉRON brand.

## Current scope
- Responsive storefront, collection filters, product catalogue, size selection and local cart interactions.
- Checkout details preview (does **not** submit, charge, store or email an order).
- Demo product catalogue and illustrative EGP prices in `config.js`.
- International destination fields and shipping/payment readiness messaging.

## Not yet live
Authentication, customer profiles, database-backed products/orders, protected administration, inventory, carrier rate/label APIs, payment processing, owner notifications, tax/duties calculation and production security are not connected. Do not accept live orders or payments using this static preview.

## Configuration
Edit `config.js` for approved product details. Supabase URL and publishable key fields are intentionally blank. Never place a Supabase `service_role` key or other private secret in browser files or GitHub.


## Supabase connection added in this build
- The browser loads Supabase JS v2 from jsDelivr and initializes it with the project URL and publishable key in `config.js`.
- On page load, the storefront attempts to read active rows from `public.products` using `id,name,description,price,sizes,image_url,is_active`.
- If active products are returned, they replace the illustrative catalogue. If the table is empty or access is denied, the page shows a status message and keeps the preview catalogue.
- This is a read-only catalogue connection check. It does not yet implement customer authentication, order creation, admin permissions, payment processing, shipping rates, or owner notifications.
- Never put a `service_role` key or other secret in `config.js` or GitHub.
