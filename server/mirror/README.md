# opendash-releases

A second place for OpenDash and the companion to find their releases when
GitHub's API does not answer them: a 403 rate limit, a scooter on mobile data
(where GitHub never answers and Cloudflare does), or the repository gone. It
speaks the part of GitHub's REST API the apps call, so it is one more base in
their ordered list of update sources (`updateSources` in the signed catalogue
can reorder or replace that list without an app update).

- `GET /gh/repos/{owner}/{repo}/releases/latest` and `…/releases?per_page=N`
  (N 1-10): GitHub's answer, cached 10 minutes, with every asset's
  `browser_download_url` pointing back here. GitHub refusing is a 502, so the
  apps try their next source.
- `GET /gh/asset/{owner}/{repo}/{tag}/{name}`: the release asset, streamed from
  GitHub and cached at Cloudflare's edge for a day. `.apk` and `.json` only.
- Only `abhijithvijayan/opendash` and `abhijithvijayan/opendash-companion`.
  Nothing is logged or stored about who asks.

A moved source cannot make the apps install something else: an APK installs
only if it is signed with the release key.

Optional secret `GITHUB_TOKEN` (`npx wrangler secret put GITHUB_TOKEN`) lifts
GitHub's limit for the Worker's own requests.

```bash
node --test server/mirror/test.mjs
cd server/mirror && npx wrangler deploy
```
