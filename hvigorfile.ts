import { appTasks, OhosAppContext, OhosHapContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';
import { hvigor } from '@ohos/hvigor';

hvigor.afterNodeEvaluate((node) => {
  const hapContext = node.getContext(OhosPluginId.OHOS_HAP_PLUGIN) as OhosHapContext | undefined;
  if (!hapContext) {
    return;
  }
  const appContext = hvigor.getRootNode().getContext(OhosPluginId.OHOS_APP_PLUGIN) as OhosAppContext | undefined;
  const versionName = appContext?.getAppJsonOpt()?.app?.versionName;
  if (!versionName) {
    return;
  }
  const buildProfile = hapContext.getBuildProfileOpt();
  for (const target of buildProfile.targets ?? []) {
    const suffix = target.name === 'default' ? '' : `-${target.name}`;
    target.output = {
      ...target.output,
      artifactName: `bangumi-hmos${suffix}-${versionName}`
    };
  }
  hapContext.setBuildProfileOpt(buildProfile);
});

export default {
  system: appTasks,
  plugins: []
};
