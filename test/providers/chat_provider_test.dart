import 'package:dose_mate/providers/chat_provider.dart';
import 'package:dose_mate/repositories/chat_repository.dart';
import 'package:dose_mate/services/ai_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockChatRepository extends Mock implements ChatRepository {}

class _MockAiService extends Mock implements AiService {}

void main() {
  test(
    'emergency message responds immediately without calling AiService',
    () async {
      final repo = _MockChatRepository();
      final ai = _MockAiService();
      final provider = ChatProvider(repo, ai);
      addTearDown(provider.dispose);

      final ok = await provider.sendMessage(
        message: 'I have chest pain and trouble breathing',
      );

      expect(ok, isTrue);
      expect(provider.messages, hasLength(1));
      expect(provider.messages.single.isEmergency, isTrue);
      expect(
        provider.messages.single.response,
        contains('Contact emergency services now'),
      );
      verifyNever(
        () => ai.askAssistant(
          message: any(named: 'message'),
          medicineName: any(named: 'medicineName'),
          genericName: any(named: 'genericName'),
        ),
      );
    },
  );
}
