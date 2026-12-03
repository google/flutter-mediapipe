import 'package:mediapipe_decision/mediapipe_decision.dart';

/// Opens Decision Maker and prewarms the question every message is asked,
/// so the first message is answered as fast as the rest.
Future<DecisionMaker> openRouter(ChoiceQuestion topics) async {
  final capabilities = await queryDecisionMakerCapabilities(
    DecisionModels.embeddingGemma2Text,
  );
  final task = await DecisionMaker.create(
    DecisionMakerOptions(
      model: DecisionModels.embeddingGemma2Text,
      // The CPU natively, the GPU in browsers.
      delegate: capabilities.supportedDelegates.first,
    ),
  );
  await task.prewarmChoice(topics);
  return task;
}

Future<void> route(List<String> messages) async {
  final topics = ChoiceQuestion({
    'shipping': 'A problem with delivery or a damaged package',
    'billing': 'A question about a charge or a refund',
    'other': 'Anything else',
  });
  final task = await openRouter(topics);
  try {
    for (final message in messages) {
      final topic = await task.evaluateChoice(message, topics);
      print('"$message" topic: ${topic.selectedKey}');
    }
  } finally {
    await task.dispose();
  }
}
