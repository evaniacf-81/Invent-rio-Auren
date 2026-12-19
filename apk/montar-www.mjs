// Monta a pasta www/ que vai dentro do APK:
// - copia o app (index.html, manifest e ícones) da raiz do repositório
// - copia para dentro do APK as bibliotecas que o app usa (Excel, leitor de código, Supabase),
//   nas mesmas versões que o index.html pede ao CDN,
//   assim o aplicativo abre e funciona mesmo sem internet desde a primeira vez
// - inclui a ponte do Capacitor, usada para salvar e compartilhar o Excel no celular
import { mkdir, readFile, writeFile, copyFile, rm } from "node:fs/promises";
import { createRequire } from "node:module";
import path from "node:path";

const raiz = path.resolve(import.meta.dirname, "..");
const www = path.resolve(import.meta.dirname, "www");
await rm(www, { recursive: true, force: true });
await mkdir(path.join(www, "vendor"), { recursive: true });

for (const f of ["manifest.json", "icon-192.png", "icon-512.png", "icon-maskable-512.png"]) {
  await copyFile(path.join(raiz, f), path.join(www, f));
}

let html = await readFile(path.join(raiz, "index.html"), "utf8");
const cdn = [...html.matchAll(/<script src="(https:\/\/cdn\.jsdelivr\.net\/[^"]+)"><\/script>/g)].map(m => m[1]);
if (!cdn.length) throw new Error("Nenhuma biblioteca externa encontrada em index.html — confira as tags <script src>.");
const require = createRequire(import.meta.url);
for (const url of cdn) {
  // https://cdn.jsdelivr.net/npm/<pacote>@<versão>/<arquivo> → mesmo arquivo do pacote npm, na mesma versão
  const m = url.match(/^https:\/\/cdn\.jsdelivr\.net\/npm\/((?:@[^/]+\/)?[^@/]+)@([^/]+)\/(.+)$/);
  if (!m) throw new Error("Endereço de biblioteca não reconhecido: " + url);
  const [, pacote, versao, arquivo] = m;
  const pkgDir = path.dirname(require.resolve(pacote + "/package.json"));
  const instalada = JSON.parse(await readFile(path.join(pkgDir, "package.json"), "utf8")).version;
  if (instalada !== versao) throw new Error(`${pacote}: index.html usa ${versao}, mas package.json instalou ${instalada}. Ajuste a versão em apk/package.json.`);
  const nome = pacote.replace(/[@/]/g, "_") + "_" + path.basename(arquivo);
  await copyFile(path.join(pkgDir, arquivo), path.join(www, "vendor", nome));
  html = html.replace(`<script src="${url}"></script>`, `<script src="vendor/${nome}"></script>`);
  console.log("biblioteca incluída:", pacote, versao);
}

await copyFile(require.resolve("@capacitor/core/dist/capacitor.js"), path.join(www, "vendor", "capacitor.js"));
const primeiro = html.indexOf("<script");
html = html.slice(0, primeiro) + '<script src="vendor/capacitor.js"></script>\n' + html.slice(primeiro);

await writeFile(path.join(www, "index.html"), html);
console.log("www pronto");
