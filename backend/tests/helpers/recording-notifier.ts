// Doble de PushNotifier para pruebas (D43, LOGIC-05): guarda cada llamada y responde lo que se le
// configure. Los avisos de alerta y los cierres van en listas separadas.
import type {
  PushAlertInput,
  PushClosedInput,
  PushNotifier,
  PushResult,
} from '../../src/notifications/push-notifier.js';

export interface RecordingNotifier extends PushNotifier {
  readonly calls: PushAlertInput[];
  readonly closedCalls: PushClosedInput[];
}

export function createRecordingNotifier(
  respond: (input: PushAlertInput) => PushResult = (input) => ({
    sent: input.tokens.length,
    failed: 0,
    invalidTokens: [],
  }),
): RecordingNotifier {
  const calls: PushAlertInput[] = [];
  const closedCalls: PushClosedInput[] = [];
  return {
    calls,
    closedCalls,
    async sendAlert(input): Promise<PushResult> {
      calls.push({ ...input, tokens: [...input.tokens] });
      return respond(input);
    },
    async sendAlertClosed(input): Promise<PushResult> {
      closedCalls.push({ ...input, tokens: [...input.tokens] });
      return { sent: input.tokens.length, failed: 0, invalidTokens: [] };
    },
  };
}
