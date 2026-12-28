// How the bot looks in Telegram: its name, picture and what it says about itself. `setup.mjs` puts it on, and the bot itself brings the words up to date once a day.
// English is for everybody whose language is not here, as in `worker.js`.
export const NAME = "Cubeam";
/** What Telegram tells the bot about: messages, and buttons pressed under them. */
export const UPDATES = ["message", "callback_query"];
export const ABOUT = {
  "": {
    // Up to 512 letters: seen in an empty chat, above START.
    description: "Cubeam is a free cleanup app for the Mac.\n\nFound a problem, or have an idea or a question? Write it here, screenshots are welcome. The answer comes to this chat.\n\nMessages are kept and studied to improve Cubeam. For safety, the time, your name, username and Telegram ID are kept too.",
    // Up to 120 letters: seen on the bot's page and beside its link.
    short: "Problems, ideas and questions about Cubeam, straight to the author of the app.",
  },
  uz: {
    description: "Cubeam: Macʼni tozalaydigan tekin ilova.\n\nXato topdingizmi, taklif yoki savolingiz bormi? Şu yerga yozing, ekran rasmini ham yuborsa böladi. Javob ham şu yerga keladi.\n\nXabarlar saqlanadi va Cubeamʼni yaxşilaş uçun örganiladi. Xavfsizlik uçun yuborilgan vaqt, ismingiz, username va Telegram ID ham saqlanadi.",
    short: "Cubeam haqida xato, taklif va savollar. Hammasi ilova muallifiga boradi.",
  },
  ru: {
    description: "Cubeam: бесплатная программа для очистки Mac.\n\nНашли ошибку, есть идея или вопрос? Напишите сюда, можно прислать и снимок экрана. Ответ придёт в этот чат.\n\nСообщения сохраняются и изучаются, чтобы улучшать Cubeam. В целях безопасности сохраняются также время отправки, ваше имя, username и Telegram ID.",
    short: "Ошибки, идеи и вопросы о Cubeam. Всё приходит автору программы.",
  },
};

/** Puts the looks on through `call(method, body)`. Returns what Telegram refused. */
export async function dress(call, picture) {
  const refused = [], put = async (method, body) => { const r = await call(method, body); if (!r.ok) refused.push(`${method}: ${r.description}`); };
  await put("setMyName", { name: NAME });
  for (const [language_code, a] of Object.entries(ABOUT)) {
    await put("setMyDescription", { description: a.description, language_code });
    await put("setMyShortDescription", { short_description: a.short, language_code });
  }
  const form = new FormData();
  form.set("photo", JSON.stringify({ type: "static", photo: "attach://picture" }));
  form.set("picture", new Blob([picture], { type: "image/jpeg" }), "cubeam.jpg");
  await put("setMyProfilePhoto", form);
  return refused;
}
