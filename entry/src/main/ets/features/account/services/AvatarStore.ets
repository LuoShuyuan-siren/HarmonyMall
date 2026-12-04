import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { fileIo as fs } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { util } from '@kit.ArkTS';
import { appContainer } from '../../../infrastructure/AppContainer';
import { refreshAccount } from '../viewmodels/AccountViewModel';

export async function getAvatar(context: common.Context): Promise<string> {
  const snapshot = appContainer.session.current();
  if (!snapshot.userId) { return ''; }
  const store = await preferences.getPreferences(context, { name: 'HarmonyMallAvatars' });
  const name = await store.get(snapshot.userId, '');
  if (!appContainer.session.isCurrent(snapshot) || typeof name !== 'string' || !/^[a-f0-9-]+\.img$/i.test(name)) { return ''; }
  const path = context.filesDir + '/avatars/' + name;
  return await fs.access(path) ? 'file://' + path : '';
}

// System picker grants access only to the selected image, no broad photo permission.
export async function chooseAvatar(context: common.Context): Promise<boolean> {
  const snapshot = appContainer.session.current();
  const userId = snapshot.userId;
  if (!userId) { throw new Error('请先登录'); }
  const picker = new photoAccessHelper.PhotoViewPicker();
  const options = new photoAccessHelper.PhotoSelectOptions();
  options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
  options.maxSelectNumber = 1;
  const selected = await picker.select(options);
  if (selected.photoUris.length === 0) { return false; }
  if (!appContainer.session.isCurrent(snapshot)) { throw new Error('账号已变化，请重新选择'); }
  const file = await fs.open(selected.photoUris[0], fs.OpenMode.READ_ONLY);
  let path = '';
  let saved = false;
  try {
    const stat = await fs.stat(file.fd);
    if (stat.size <= 0 || stat.size > 20 * 1024 * 1024) { throw new Error('请选择20MB以内的图片'); }
    const source = image.createImageSource(file.fd);
    try {
      const info = await source.getImageInfo();
      if (info.size.width > 12000 || info.size.height > 12000) { throw new Error('图片尺寸过大，请选择较小图片'); }
    } finally { await source.release(); }
    const dir = context.filesDir + '/avatars';
    if (!await fs.access(dir)) { await fs.mkdir(dir, true); }
    const name = util.generateRandomUUID() + '.img';
    path = dir + '/' + name;
    await fs.copyFile(file.fd, path);
    const store = await preferences.getPreferences(context, { name: 'HarmonyMallAvatars' });
    // Prepare metadata before acquiring the shared session/write queue.
    const previous = await store.get(userId, '');
    await appContainer.database.run(async (): Promise<void> => {
      if (!appContainer.session.isCurrent(snapshot)) { throw new Error('账号已变化，请重新选择'); }
      await store.put(userId, name);
      try { await store.flush(); } catch (error) { await store.put(userId, previous); throw new Error('头像保存失败，请重试'); }
      saved = true;
    });
    if (typeof previous === 'string' && /^[a-f0-9-]+\.img$/i.test(previous)) {
      try { await fs.unlink(dir + '/' + previous); } catch (error) { /* Old cache cleanup is best effort. */ }
    }
    refreshAccount();
    return true;
  } finally {
    await fs.close(file);
    if (!saved && path) { try { await fs.unlink(path); } catch (error) {} }
  }
}
