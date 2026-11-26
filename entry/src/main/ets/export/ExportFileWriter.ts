import { fileIo, picker } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { copyBetween } from '../app/DocumentTransfer';
import { formatFileStamp } from './MarkdownText';
import { EXPORT_FILE_PREFIX, expiredExports } from './ExportRetention';

/** Folder under the app sandbox that holds exported documents. */
export const EXPORT_DIR_NAME = 'exports';

/** Builds a file name from the export time, e.g. cogit-export-20261027-0845.md. */
export function buildExportFileName(timestamp: number): string {
  return `${EXPORT_FILE_PREFIX}-${formatFileStamp(timestamp)}.md`;
}

/** Writes the document into the sandbox export folder and returns its absolute path. */
export async function writeExportFile(context: common.Context, fileName: string, content: string): Promise<string> {
  const directory = `${context.filesDir}/${EXPORT_DIR_NAME}`;
  if (!fileIo.accessSync(directory)) {
    fileIo.mkdirSync(directory, true);
  }
  const filePath = `${directory}/${fileName}`;
  const file = await fileIo.open(filePath, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE |
    fileIo.OpenMode.TRUNC);
  try {
    await fileIo.write(file.fd, content);
  } finally {
    await fileIo.close(file);
  }
  pruneOldExports(directory, fileName);
  return filePath;
}

/** Writes binary export content (figure images) into the same sandbox folder. */
export async function writeExportBytes(context: common.Context, fileName: string,
  data: ArrayBuffer): Promise<string> {
  const directory = `${context.filesDir}/${EXPORT_DIR_NAME}`;
  if (!fileIo.accessSync(directory)) {
    fileIo.mkdirSync(directory, true);
  }
  const filePath = `${directory}/${fileName}`;
  const file = await fileIo.open(filePath, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE |
    fileIo.OpenMode.TRUNC);
  try {
    await fileIo.write(file.fd, data);
  } finally {
    await fileIo.close(file);
  }
  return filePath;
}

/** Keeps the newest exports only; file names carry a sortable timestamp. */
function pruneOldExports(directory: string, keepName: string): void {
  try {
    for (const name of expiredExports(fileIo.listFileSync(directory), keepName)) {
      try {
        fileIo.unlinkSync(`${directory}/${name}`);
      } catch (error) {
        // A file shared or pinned elsewhere may refuse deletion; keep it and move on.
      }
    }
  } catch (error) {
    // Directory listing is best-effort; the export itself already succeeded.
  }
}

/**
 * Hands PNG bytes to the system save dialog and copies them to the place the author picks.
 * Returns a readable location label, or an empty string when the author closes the dialog.
 */
export async function saveExportBytesToUser(context: common.Context, fileName: string,
  data: ArrayBuffer): Promise<string> {
  const staged = await writeExportBytes(context, fileName, data);
  try {
    const options = new picker.DocumentSaveOptions();
    options.newFileNames = [fileName];
    options.fileSuffixChoices = ['PNG|.png'];
    const uris = await new picker.DocumentViewPicker(context).save(options);
    if (uris.length === 0) {
      return '';
    }
    await copyBetween(staged, uris[0]);
    return savedLocationLabel(uris[0]);
  } finally {
    removeQuietly(staged);
  }
}

/** Turns the saved document URI into the place the author picked, e.g. Download/xxx.png. */
export function savedLocationLabel(uri: string): string {
  let text = uri;
  const scheme = 'file://';
  if (text.startsWith(scheme)) {
    text = text.substring(scheme.length);
  }
  const userRoot = 'docs/storage/Users/currentUser/';
  if (text.startsWith(userRoot)) {
    text = text.substring(userRoot.length);
  }
  return decodeURI(text);
}

function removeQuietly(path: string): void {
  try {
    fileIo.unlinkSync(path);
  } catch (error) {
    // The saved copy is already in place; a staged file left behind is harmless.
  }
}
