# VÉRON connected storefront package

Includes customer email/password sign-up and sign-in, live catalogue, stock display, a secure atomic order RPC, and a protected admin page for products and order statuses.

## Activation required (not done automatically)
1. Run `supabase_setup.sql` once in Supabase SQL Editor.
2. Create the owner's account from the storefront.
3. Promote only the owner's account to admin by running the final commented UPDATE in `supabase_setup.sql` with the owner's email.
4. Upload/replace all repository files in GitHub and wait for GitHub Pages.

Checkout creates pending order requests only. Payment gateways, live carrier rates/labels, taxes/duties, and automated notifications are NOT activated. Do not accept payment or promise delivery until providers are configured and tested. Never place service_role keys or passwords in frontend files.
