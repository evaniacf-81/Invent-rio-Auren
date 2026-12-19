// Ajusta o projeto Android gerado pelo Capacitor:
// permissões de câmera (leitura de código de barras) e localização (GPS da contagem),
// ícone da Auren, cor da barra e número da versão.
import { readFile, writeFile, cp } from "node:fs/promises";
import path from "node:path";

const app = path.resolve(import.meta.dirname, "android", "app");
const main = path.join(app, "src", "main");

const mf = path.join(main, "AndroidManifest.xml");
let xml = await readFile(mf, "utf8");
const perms = [
  '<uses-permission android:name="android.permission.CAMERA" />',
  '<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />',
  '<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />',
  '<uses-feature android:name="android.hardware.camera" android:required="false" />',
  '<uses-feature android:name="android.hardware.location.gps" android:required="false" />'
].filter(p => !xml.includes(p));
if (!xml.includes("</manifest>")) throw new Error("AndroidManifest.xml inesperado");
xml = xml.replace("</manifest>", "    " + perms.join("\n    ") + "\n</manifest>");
await writeFile(mf, xml);

await cp(path.resolve(import.meta.dirname, "res"), path.join(main, "res"), { recursive: true, force: true });
const cor = path.join(main, "res", "values", "ic_launcher_background.xml");
await writeFile(cor, '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">#170054</color>\n</resources>\n');

const gradle = path.join(app, "build.gradle");
let g = await readFile(gradle, "utf8");
const n = parseInt(process.env.VERSAO || "1", 10);
g = g.replace(/versionCode \d+/, `versionCode ${n}`).replace(/versionName "[^"]*"/, `versionName "1.${n}"`);
await writeFile(gradle, g);
console.log("projeto Android configurado, versão", n);
