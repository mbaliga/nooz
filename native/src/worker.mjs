// build/worker.js: the parsing thread of the QML app (a WorkerScript).
import { work } from './work.mjs';

/* global WorkerScript */
WorkerScript.onMessage = (m) => { WorkerScript.sendMessage({ id: m.id, result: work(m.job) }); };
