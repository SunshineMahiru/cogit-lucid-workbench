import { HdsSnackBar, SnackBarIconOptions, SnackBarMessageOptions, SnackBarOperationOptions, SnackBarStyleOptions, SnackBarOperationType } from '@kit.UIDesignKit';
import { ColorMetrics } from '@kit.ArkUI';
import { OfficialTokens } from '../theme/OfficialTokens';
import { snackbarStyle } from '../theme/HdsStyle';

const FEEDBACK = snackbarStyle();

/** Shows a non-modal feedback bar; the message passes through verbatim and never blocks input. */
export function showFeedback(uiContext: UIContext, message: string): void {
  const icon: SnackBarIconOptions = {};
  const content: SnackBarMessageOptions = {
    content: message,
    contentColor: ColorMetrics.resourceColor(OfficialTokens.color.textPrimary)
  };
  const operation: SnackBarOperationOptions = {
    operationType: SnackBarOperationType.CLOSE_BUTTON_ONLY,
    cancelButtonId: 'feedback.snackbar.close'
  };
  const style: SnackBarStyleOptions = {
    backgroundColor: ColorMetrics.resourceColor(OfficialTokens.color.secondary),
    duration: FEEDBACK.durationMs
  };
  const bar = new HdsSnackBar(uiContext);
  bar.show(icon, content, operation, style);
}
