import {installWorkerQueue, loadVerifiedRuntime, withoutNulls} from
  '../../mediapipe_core/assets/verified_runtime.js';

const loadRuntime = baseUrl =>
  loadVerifiedRuntime(new URL('runtime.json', import.meta.url), baseUrl, 'Decision');

// Google's method for each request, with its batch and prewarm forms.
const methods = {
  boolean: (task, input, question) => task.evaluateBoolean(input.text, question),
  choice: (task, input, question) => task.evaluateChoice(input.text, question),
  score: (task, input, question) => task.evaluateScore(input.text, question),
  booleanBatch: (task, input, question) =>
    task.evaluateBooleanBatch(input.texts, question, input.sharedPrefix ?? undefined),
  choiceBatch: (task, input, question) =>
    task.evaluateChoiceBatch(input.texts, question, input.sharedPrefix ?? undefined),
  scoreBatch: (task, input, question) =>
    task.evaluateScoreBatch(input.texts, question, input.sharedPrefix ?? undefined),
  // Google's prewarm calls resolve to nothing; null reaches Dart as JSON.
  prewarmBoolean: (task, input, question) => task.prewarmBoolean(question).then(() => null),
  prewarmChoice: (task, input, question) => task.prewarmChoice(question).then(() => null),
  prewarmScore: (task, input, question) => task.prewarmScore(question).then(() => null),
  // A fitted head reaches Dart as base64, since replies are JSON.
  exportFittedHeadBoolean: (task, input, question) =>
    task.exportFittedHeadBoolean(question).then(toBase64),
  exportFittedHeadChoice: (task, input, question) =>
    task.exportFittedHeadChoice(question).then(toBase64),
};

function toBase64(bytes) {
  let binary = '';
  for (let i = 0; i < bytes.length; i += 0x8000) {
    binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  }
  return btoa(binary);
}

// Dart sends a fitted head as base64; Google's API takes a Uint8Array.
function withFittedHead(question) {
  if (typeof question.fittedHead !== 'string') return question;
  const binary = atob(question.fittedHead);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return {...question, fittedHead: bytes};
}

let task;
installWorkerQueue(run);

async function run(type, input) {
  if (type === 'create') {
    const {modelBytes, modelPath, delegate = 'CPU', runtimeBaseUrl, maxNumTokens,
      skipHeadCompatibilityCheck} = input;
    const {bundle: {DecisionMaker}, files} = await loadRuntime(runtimeBaseUrl);
    task = await DecisionMaker.createFromOptions(files, {
      baseOptions: {delegate, ...(modelBytes ? {modelAssetBuffer: modelBytes} : {modelAssetPath: modelPath})},
      ...withoutNulls({maxNumTokens, skipHeadCompatibilityCheck}),
    });
    return null;
  }
  if (type === 'close') {
    task?.close();
    task = undefined;
    return null;
  }
  if (!task) throw new Error('MediaPipe Decision Maker is closed');
  const method = methods[input.method];
  if (!method) throw new Error('Unsupported Decision Maker request: ' + input.method);
  return JSON.stringify(await method(task, input, withFittedHead(withoutNulls(input.question))));
}
