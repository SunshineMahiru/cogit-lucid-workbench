import { HdsPageHeader } from './HdsPageHeader';

/** Main-tab title bar: the primary HDS header with one optional text action on the right. */
@ComponentV2
export struct TabHeader {
  @Param title: string = '';
  /** Kept for callers that still pass it; the HDS primary bar fixes its own height. */
  @Param compact: boolean = false;
  @Param actionLabel: string = '';
  @Param actionId: string = '';
  @Param showBack: boolean = false;
  @Param backId: string = 'nav.destination.back';
  @Event onAction: () => void = () => {
  };
  @Event onBack: () => void = () => {
  };

  build() {
    HdsPageHeader({
      title: this.title,
      actionLabel: this.actionLabel,
      actionId: this.actionId,
      showBack: this.showBack,
      backId: this.backId,
      onAction: () => {
        this.onAction();
      },
      onBack: () => {
        this.onBack();
      }
    })
  }
}
