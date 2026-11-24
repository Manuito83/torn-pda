import { checkInMain } from "../pass";
import { serveChecks, startSweeperApp } from "./thread_pool";

startSweeperApp();
serveChecks(checkInMain);
