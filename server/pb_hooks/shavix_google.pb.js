/// <reference path="../pb_data/types.d.ts" />
// =====================================================================
//  POST /api/shavix/google-native   { "idToken": "<Google ID token>" }
//
//  Native Google sign-in for the Android app (Credential Manager).
//  The token is verified with Google's tokeninfo endpoint:
//    aud            = our Web client id   (token was issued for Shavix)
//    iss            = accounts.google.com
//    exp            > now
//    email_verified = true
//  Then the user is found by email or created (WITHOUT a role – the
//  role is only ever set by the admin). If an existing account was never
//  verified, its password is replaced by a random one: whoever created
//  it without owning the mailbox can no longer sign in with it.
//  Response: the standard PocketBase auth response {token, record, meta}.
// =====================================================================

routerAdd("POST", "/api/shavix/google-native", (e) => {
  const lib = require(`${__hooks}/shavix_lib.js`);
  const data = lib.body(e);
  const idToken = String(data.idToken || "").trim();
  if (!idToken || idToken.length > 8192 || idToken.split(".").length !== 3) {
    throw new BadRequestError("invalid_token");
  }

  let res;
  try {
    res = $http.send({
      url: "https://oauth2.googleapis.com/tokeninfo?id_token=" + encodeURIComponent(idToken),
      method: "GET",
      timeout: 12,
    });
  } catch (err) {
    e.app.logger().warn("google tokeninfo unreachable", "error", String(err));
    throw new ApiError(503, "google_unreachable");
  }
  if (res.statusCode !== 200 || !res.json) {
    throw new UnauthorizedError("token_rejected");
  }
  const t = res.json;

  if (String(t.aud || "") !== lib.WEB_CLIENT_ID) throw new UnauthorizedError("bad_audience");
  const iss = String(t.iss || "");
  if (iss !== "accounts.google.com" && iss !== "https://accounts.google.com") throw new UnauthorizedError("bad_issuer");
  const now = Math.floor(Date.now() / 1000);
  if (!(Number(t.exp) > now)) throw new UnauthorizedError("token_expired");
  if (String(t.email_verified) !== "true") throw new UnauthorizedError("email_not_verified");

  const email = String(t.email || "").trim().toLowerCase();
  if (!email || email.indexOf("@") < 1) throw new UnauthorizedError("no_email");
  const name = String(t.name || t.given_name || "").trim().slice(0, 80);

  let user = null;
  try {
    user = e.app.findAuthRecordByEmail("users", email);
  } catch (_) {
    user = null;
  }

  if (!user) {
    const col = e.app.findCollectionByNameOrId("users");
    user = new Record(col);
    user.setEmail(email);
    user.setRandomPassword();
    user.setVerified(true);
    user.set("emailVisibility", false);
    if (name) user.set("name", name);
    // no "role" on purpose (empty = student)
    e.app.save(user);
  } else {
    let dirty = false;
    if (!user.verified()) {
      // the mailbox owner just proved ownership through Google
      user.setRandomPassword();
      user.setVerified(true);
      dirty = true;
    }
    if (!user.getString("name") && name) {
      user.set("name", name);
      dirty = true;
    }
    if (dirty) e.app.save(user);
  }

  return $apis.recordAuthResponse(e, user, "google", {
    name: name,
    avatarURL: String(t.picture || ""),
  });
}, $apis.bodyLimit(16384));
