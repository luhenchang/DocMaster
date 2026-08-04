import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', (err as Error).message);
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');

      // Get main window and enable immersive full-screen mode
      window.getLastWindow(this.context, (err, data) => {
        if (err.code) {
          hilog.error(DOMAIN, 'testTag', 'Failed to obtain the window. Cause: %{public}s', (err as Error).message);
          return;
        }
        if (data) {
          // Hide system bars for full immersive experience
          data.setWindowLayoutFullScreen(true).then(() => {
            hilog.info(DOMAIN, 'testTag', 'Succeeded in setting full screen.');
          }).catch((err: Error) => {
            hilog.error(DOMAIN, 'testTag', 'Failed to set full screen. Cause: %{public}s', err.message);
          });

          // Make navigation bar transparent
          data.setWindowBackgroundColor('#00000000');
        }
      });

      // Set color mode
      try {
        this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
      } catch (err) {
        hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', (err as Error).message);
      }
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}
