# VÉRON — Storefront foundation

A responsive black-and-silver storefront foundation for VÉRON.

## Included
- Responsive editorial homepage and collection grid
- Category filters
- Product size selection and shopping bag
- Checkout form interface with clear preview-only notice
- Account interface placeholder
- Instagram/TikTok link settings
- Editable catalog in `config.js`

## Important launch status
This is a **front-end foundation**, not yet a live production store. The checkout currently does not transmit orders, customer accounts are not connected to secure authentication, and the cart is not backed by a server. Do not accept real customer orders until a secure backend, database, owner notifications, privacy notice, terms, shipping/returns details, and appropriate payment/delivery arrangements are configured and tested.

## Customize before launch
1. Edit `config.js` with verified Instagram and TikTok URLs.
2. Replace demo products, prices, descriptions, and sizes with actual approved catalog information.
3. Replace the CSS-generated product artwork with real product photography.
4. Connect a secure backend/database and authentication provider.
5. Configure order notifications to a brand-controlled email or dashboard.
6. Add privacy, terms, delivery, returns, and contact information.
7. Test the complete order journey before publishing.

## Free hosting
This project can be hosted on a static hosting free tier (for example, GitHub Pages or Cloudflare Pages), subject to each provider's current terms and limits. Static hosting alone does **not** provide secure customer accounts or an order database.

## Safety and privacy
Do not put passwords, API secrets, private phone numbers, or customer data in public source files. Use a brand-controlled contact channel approved by the responsible adult/business owner.
