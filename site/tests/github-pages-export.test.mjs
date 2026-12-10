import assert from "node:assert/strict";
import { access, readFile, readdir } from "node:fs/promises";
import test from "node:test";
import {
  githubPagesBasePath,
  githubPagesOrigin,
  githubPagesURL,
  validateGitHubPagesPublication,
} from "../lib/github-pages-publication.mjs";

const root = new URL("../", import.meta.url);
const output = new URL("out/", root);
const siteURL = githubPagesURL;
const basePath = githubPagesBasePath;

test("requires independent site approval while keeping the app release on hold", () => {
  const sitePublication = { state: "approved", siteURL: githubPagesOrigin };
  const releasePublication = { state: "holding", releaseURL: null };
  assert.deepEqual(validateGitHubPagesPublication(sitePublication, releasePublication), {
    basePath,
    origin: githubPagesOrigin,
    siteURL,
  });

  for (const [site, release] of [
    [{ state: "holding", siteURL: null }, releasePublication],
    [{ state: "approved", siteURL: "https://example.com" }, releasePublication],
    [sitePublication, { state: "published", releaseURL: "https://github.com/example/release" }],
    [sitePublication, { state: "holding", releaseURL: "https://github.com/example/release" }],
  ]) {
    assert.throws(() => validateGitHubPagesPublication(site, release));
  }
});

async function filesBelow(directory, prefix = "") {
  const files = [];
  for (const entry of await readdir(directory, { withFileTypes: true })) {
    assert.equal(entry.isSymbolicLink(), false, "Pages output must not contain symbolic links");
    const relativePath = `${prefix}${entry.name}`;
    const entryURL = new URL(encodeURIComponent(entry.name) + (entry.isDirectory() ? "/" : ""), directory);
    if (entry.isDirectory()) files.push(...await filesBelow(entryURL, `${relativePath}/`));
    else files.push(relativePath);
  }
  return files;
}

test("exports the approved indexable holding site under the repository base path", async () => {
  const html = await readFile(new URL("index.html", output), "utf8");

  assert.equal(siteURL, "https://ggulbae.github.io/easy-switch/");
  assert.match(html, /href="https:\/\/github\.com\/GGULBAE\/easy-switch"/);
  assert.match(html, /Easy Switch on GitHub/);
  assert.match(html, new RegExp(`<link rel="canonical" href="${siteURL}"`));
  assert.match(html, new RegExp(`<meta property="og:url" content="${siteURL}"`));
  assert.doesNotMatch(html, /<meta name="robots" content="noindex/i);
  assert.match(html, /There is no supported public download today\./);
  assert.doesNotMatch(html, /releases\/tag\/v0\.1\.0/);
  assert.doesNotMatch(html, /Download the unsigned DMG and checksum/);

  const relativeAttributeURLs = [
    ...html.matchAll(/\b(?:content|href|poster|src)="(\/[^"\s]+)"/g),
  ].map((match) => match[1]);
  assert.ok(relativeAttributeURLs.length > 0, "the URL audit must inspect rendered attributes");
  assert.deepEqual(
    relativeAttributeURLs.filter((url) => !url.startsWith(`${basePath}/`)),
    [],
    "every root-relative rendered asset URL must carry the repository base path",
  );

  for (const assetPath of [
    "/brand-mark.svg",
    "/beta-og.png",
    "/gallery/beta-menu-bar.png",
    "/gallery/beta-profile-editor.png",
    "/gallery/beta-apply-review.png",
  ]) {
    assert.match(html, new RegExp(`${basePath}${assetPath.replaceAll("/", "\\/")}`));
    await access(new URL(assetPath.slice(1), output));
  }
  assert.doesNotMatch(html, /\/gallery\/02-edit-display\.png|<video\b/);
  assert.match(html, new RegExp(`<link rel="icon" href="${siteURL}brand-mark\\.svg" type="image/svg\\+xml"`));
  assert.match(html, /href="https:\/\/github\.com\/sponsors\/GGULBAE"/);

  assert.match(html, new RegExp(`${basePath}/_next/`));
  await access(new URL(".nojekyll", output));
});

test("keeps the exported artifact static and free of deploy-time links", async () => {
  const files = await filesBelow(output);
  assert.ok(files.includes("index.html"));
  assert.ok(files.includes(".nojekyll"));
  assert.ok(files.some((path) => path.startsWith("_next/static/") && path.endsWith(".js")));
  assert.equal(files.some((path) => path.endsWith(".php") || path.endsWith(".rb")), false);
});
