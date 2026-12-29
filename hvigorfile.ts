import * as fs from 'fs';
import * as path from 'path';
import { appTasks, OhosAppContext, OhosHapContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';
import { hvigor } from '@ohos/hvigor';

function syncModulePackageVersion(modulePath: string, versionName: string): void {
  const pkgPath = path.join(modulePath, 'oh-package.json5');
  if (!fs.existsSync(pkgPath)) {
    return;
  }
  const content = fs.readFileSync(pkgPath, 'utf8');
  const versionPattern = /(["']?version["']?\s*:\s*["'])([^"']*)(["'])/;
  const match = content.match(versionPattern);
  if (!match || match[2] === versionName) {
    return;
  }
  const updated = content.replace(versionPattern, `$1${versionName}$3`);
  fs.writeFileSync(pkgPath, updated, 'utf8');
  console.info(`[version-sync] Updated ${pkgPath}: ${match[2]} -> ${versionName}`);
}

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
  syncModulePackageVersion(node.getNodePath(), versionName);
  const buildProfile = hapContext.getBuildProfileOpt();
  for (const target of buildProfile.targets ?? []) {
    const suffix = target.name === 'default' ? '' : `-${target.name}`;
    target.output = {
      ...target.output,
      artifactName: `bangumi-ark${suffix}-${versionName}`
    };
  }
  hapContext.setBuildProfileOpt(buildProfile);
});

export default {
  system: appTasks,
  plugins: []
};
