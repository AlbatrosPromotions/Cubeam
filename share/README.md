# Anonim maʼlumot serveri

Rozi boʻlgan odamlarning Cubeamʼidan kelgan maʼlumotni qoʻshib boradi va natijani faqat muallifga koʻrsatadi. Cloudflare Workers va D1, bepul tarif yetadi. Nima keladi va nima kelmaydi: `docs/architecture.md`, "Anonim maʼlumot".

## Joylash
Hammasi `share/` ichida, bir marta:
1. `npx wrangler@4 d1 create cubeam-hisob`, chiqqan raqamni `wrangler.jsonc` dagi `database_id` ga yozing.
2. `npx wrangler@4 d1 execute cubeam-hisob --remote --file schema.sql`
3. `npx wrangler@4 deploy`
4. `bot/` ichida `npx wrangler@4 deploy`: `/natija` shu serverni taniydi.

Keyin kod oʻzgarsa, faqat 3-qadam. Maxfiy kalit yoʻq.

## Natijalar
Botga `/natija` yozing. Havola 10 daqiqa va bir marta ishlaydi, keyin shu brauzerda 7 kun ochiq turadi.

## Sinash
`node --test share/*.test.mjs`. Shu Macʼda: `npx wrangler@4 d1 execute cubeam-hisob --local --file schema.sql`, keyin `npx wrangler@4 dev --local --port 8799`.
