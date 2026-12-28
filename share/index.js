import { WorkerEntrypoint } from "cloudflare:workers";
import { link } from "./worker.js";

export { default } from "./worker.js";
/** Only for the bot, which is bound to it by name in its own settings. It has no address on the internet. */
export class Door extends WorkerEntrypoint {
  link() { return link(this.env); }
}
