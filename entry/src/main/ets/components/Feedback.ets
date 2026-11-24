import { HdsSnackBar, SnackBarIconOptions, SnackBarMessageOptions, SnackBarOperationOptions, SnackBarStyleOptions, SnackBarOperationType } from '@kit.UIDesignKit';
import { ColorMetrics } from '@kit.ArkUI';
import { AppTheme } from '../theme/AppTheme';
import { snackbarStyle } from '../theme/HdsStyle';

const FEEDBACK = snackbarStyle();

/** Shows a non-modal feedback bar; the message passes through verbatim and never blocks input. */
export function showFeedback(uiContext: UIContext, message: string): void {
  const icon: SnackBarIconOptions = {};
  const content: SnackBarMessageOptions = {
    content: message,
    contentColor: ColorMetrics.resourceColor(AppTheme.color.ink)
  };
  const operation: SnackBarOperationOptions = {
    operationType: SnackBarOperationType.CLOSE_BUTTON_ONLY,
    cancelButtonId: 'feedback.snackbar.close'
  };
  const style: SnackBarStyleOptions = {
    backgroundColor: ColorMetrics.resourceColor(AppTheme.color.surface),
    duration: FEEDBACK.durationMs
  };
  const bar = new HdsSnackBar(uiContext);
  bar.show(icon, content, operation, style);
}