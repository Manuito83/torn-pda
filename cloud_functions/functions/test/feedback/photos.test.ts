import { test } from "node:test";
import * as assert from "node:assert/strict";
import { PHOTO_EVERY_MS, photoDue, photoFields, photoFromProfile, withPhotos } from "../../src/feedback/photos";

const NOW = 1_800_000_000_000;
const NEW = "https://profileimages.torn.com/new-photo.png";

test("only Torn's image host is accepted", () => {
  assert.equal(photoFromProfile({ profile_image: NEW }), NEW);
  assert.equal(photoFromProfile({ profile_image: "http://profileimages.torn.com/a.png" }), undefined);
  assert.equal(photoFromProfile({ profile_image: "https://evil.example/profileimages.torn.com/a.png" }), undefined);
  assert.equal(photoFromProfile({ profile_image: "https://profileimages.torn.com.evil.example/a.png" }), undefined);
  assert.equal(photoFromProfile({}), undefined);
});

test("a new photo replaces the saved one", () => {
  assert.deepEqual(photoFields({ profile_image: NEW }, NOW), { photo: NEW, photoAt: NOW });
});

test("no photo in the profile clears the saved one", () => {
  assert.deepEqual(photoFields({ name: "x" }, NOW), { photo: null, photoAt: NOW });
});

test("Torn failing keeps the photo and asks again within the hour", () => {
  for (const answer of [undefined, { error: { code: 5 } }]) {
    const fields = photoFields(answer, NOW);
    assert.equal("photo" in fields, false);
    assert.equal(photoDue(fields.photoAt, NOW), false);
    assert.equal(photoDue(fields.photoAt, NOW + 60 * 60 * 1000), true);
  }
});

test("the photo is due once a day", () => {
  assert.equal(photoDue(undefined, NOW), true);
  assert.equal(photoDue(NOW - PHOTO_EVERY_MS + 1, NOW), false);
  assert.equal(photoDue(NOW - PHOTO_EVERY_MS, NOW), true);
});

test("rows get the photo of their author and keep nothing when missing", () => {
  const rows = [{ id: "a", authorPlayerId: 1 }, { id: "b", authorPlayerId: 2 }, { id: "c" }];
  assert.deepEqual(withPhotos(rows, new Map([[1, NEW]])), [
    { id: "a", authorPlayerId: 1, authorPhoto: NEW }, rows[1], rows[2]]);
});
