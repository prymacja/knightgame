(function () {
  "use strict";

  const data = window.CHARACTER_CREATOR_DATA || {};
  const nameInput = document.getElementById("character-name");
  const nameFeedback = document.getElementById("name-feedback");
  const cognomenInput = document.getElementById("cognomen");
  const cognomenNote = document.getElementById("cognomen-note");
  const skinTone = document.getElementById("skin-tone");
  const hairstyle = document.getElementById("hairstyle");
  const hairColor = document.getElementById("hair-color");
  const beardStyle = document.getElementById("beard-style");
  const appearanceNote = document.getElementById("appearance-note");
  const unlockedList = document.getElementById("unlocked-cognomens");
  const portrait = document.getElementById("portrait");
  const continueButton = document.getElementById("continue-button");
  const continueFeedback = document.getElementById("continue-feedback");

  const JESUS_MESSAGE = "Sorry, you cannot chose this name";
  const UNKNOWN_MESSAGE = "This doesn't appear to be a recognized Christian name - are you sure you want to continue without a patron saint?";

  function normalize(value) {
    return String(value || "")
      .normalize("NFKD")
      .replace(/[\u0300-\u036f]/g, "")
      .toLocaleLowerCase()
      .replace(/[^a-z0-9]/g, "");
  }

  const namesByKey = new Map((data.saintNames || []).map((row) => [normalize(row.name), row]));
  const significantByKey = new Map((data.significantNames || []).map((row) => [normalize(row.name), row]));
  const aliasesByKey = new Map((data.aliases || []).map((row) => [normalize(row.input), row]));
  const rejectedNameKeys = new Set((data.rejectedInputs || []).map(normalize));
  const nameRoll = (data.significantNames || []).map((row) => row.name).filter(Boolean);
  const featureNames = new Set((data.cognomens && data.cognomens.feature) || []);
  Object.values(data.appearanceMap || {}).forEach((group) => {
    Object.values(group).forEach((items) => items.forEach((name) => featureNames.add(name)));
  });

  function setFeedback(element, message, style) {
    element.textContent = message || "";
    element.className = "feedback" + (style ? " " + style : "");
  }

  function choosePreferredPatron(nameRow, alias) {
    if (alias && alias.exception) return alias.patron;
    const key = normalize((alias && alias.canonicalName) || (nameRow && nameRow.name) || "");
    const important = significantByKey.get(key);
    if (important) return important.patron || important;
    if (alias && alias.patron) return alias.patron;
    return nameRow || null;
  }

  function checkName() {
    const entered = nameInput.value.trim();
    const key = normalize(entered);
    continueButton.disabled = false;
    continueFeedback.textContent = "";

    if (!key) {
      setFeedback(nameFeedback, "Enter a name to check for a patron saint.", "quiet");
      return { kind: "empty" };
    }
    if (key === "jesus") {
      setFeedback(nameFeedback, JESUS_MESSAGE, "error");
      continueButton.disabled = true;
      return { kind: "blocked", message: JESUS_MESSAGE };
    }

    if (rejectedNameKeys.has(key)) {
      setFeedback(nameFeedback, UNKNOWN_MESSAGE, "warning");
      return { kind: "unknown", message: UNKNOWN_MESSAGE };
    }

    const alias = aliasesByKey.get(key);
    if (alias && alias.accepted) {
      const patron = choosePreferredPatron(null, alias);
      if (alias.exception) {
        setFeedback(nameFeedback,
          "Recognized under the requested historical exception. Blessed John Thorne (religious name Arthur) is the linked figure. He was beatified, not canonized.",
          "success");
        return { kind: "recognized", patron: patron, alias: alias };
      }
      const feast = patron && patron.feast ? " Feast day " + patron.feast + "." : "";
      const patronOf = patron && patron.patronOf ? " Patron saint of " + patron.patronOf + "." : "";
      setFeedback(nameFeedback,
        "Recognized as " + (alias.canonicalName || alias.targetLabel || entered) + ". Patron saint " +
        (patron ? patron.name : alias.targetLabel || "") + "." + feast + patronOf,
        "success");
      return { kind: "recognized", patron: patron, alias: alias };
    }

    const direct = namesByKey.get(key);
    if (direct) {
      const patron = choosePreferredPatron(direct, null);
      const feast = patron && patron.feast ? " Feast day " + patron.feast + "." : "";
      const patronOf = patron && patron.patronOf ? " Patron saint of " + patron.patronOf + "." : "";
      setFeedback(nameFeedback,
        "Recognized Christian name. Patron saint " + (patron ? patron.name : direct.name) + "." + feast + patronOf,
        "success");
      return { kind: "recognized", patron: patron };
    }

    setFeedback(nameFeedback, UNKNOWN_MESSAGE, "warning");
    return { kind: "unknown", message: UNKNOWN_MESSAGE };
  }

  function appearanceCognomens() {
    const unlocked = [];
    const map = data.appearanceMap || {};
    (map.skinTone && map.skinTone[skinTone.value] || []).forEach((item) => unlocked.push(item));
    (map.hairstyle && map.hairstyle[hairstyle.value] || []).forEach((item) => unlocked.push(item));
    if (!['bald', 'shaved'].includes(hairstyle.value)) {
      (map.hairColor && map.hairColor[hairColor.value] || []).forEach((item) => unlocked.push(item));
    }
    if (beardStyle.value !== "none") {
      (map.beard && map.beard[hairColor.value] || []).forEach((item) => unlocked.push(item));
    }
    return Array.from(new Set(unlocked));
  }

  function updateAppearance() {
    portrait.className = "portrait skin-" + skinTone.value + " hair-" + hairstyle.value +
      " hair-color-" + hairColor.value + " beard-" + beardStyle.value;
    const unlocked = appearanceCognomens();
    const beardFeatures = (((data.appearanceMap || {}).beard || {})[hairColor.value] || []);
    if (featureNames.has(cognomenInput.value) && !unlocked.includes(cognomenInput.value)) {
      cognomenInput.value = "The Brave";
      cognomenNote.textContent = "The previous feature cognomen was reset after the appearance change.";
    }
    unlockedList.textContent = "";
    if (!unlocked.length) {
      const item = document.createElement("li");
      item.textContent = "None unlocked";
      unlockedList.appendChild(item);
    } else {
      unlocked.forEach((name) => {
        const item = document.createElement("li");
        item.textContent = name;
        unlockedList.appendChild(item);
      });
    }
    if (hairstyle.value === "tonsure") {
      setFeedback(appearanceNote, "Tonsure adds its linked cognomens to the random pool.", "quiet");
    } else if (beardStyle.value !== "none" && beardFeatures.length) {
      setFeedback(appearanceNote, "Beard cognomens use the selected hair color.", "quiet");
    } else if (unlocked.length) {
      setFeedback(appearanceNote, "The selected portrait choices add these cognomens to the random pool.", "quiet");
    } else {
      setFeedback(appearanceNote, "No cognomens are unlocked by these portrait choices.", "quiet");
    }
  }

  function randomizeCognomen() {
    const categories = data.cognomens || {};
    const matchedFeatures = appearanceCognomens();
    const candidates = Array.from(new Set([...(categories.generic || []), ...matchedFeatures]));
    if (!candidates.length) {
      cognomenNote.textContent = "No cognomens are available for this portrait.";
      return;
    }
    cognomenInput.value = candidates[Math.floor(Math.random() * candidates.length)];
    cognomenNote.textContent = matchedFeatures.includes(cognomenInput.value)
      ? "This cognomen matches the current appearance choices."
      : "Cognomens are randomized and cannot be typed.";
  }

  document.getElementById("random-name").addEventListener("click", function () {
    if (!nameRoll.length) {
      setFeedback(nameFeedback, "The 366-name data file is unavailable.", "warning");
      return;
    }
    nameInput.value = nameRoll[Math.floor(Math.random() * nameRoll.length)];
    checkName();
  });
  document.getElementById("random-cognomen").addEventListener("click", randomizeCognomen);
  nameInput.addEventListener("input", checkName);
  skinTone.addEventListener("change", updateAppearance);
  hairstyle.addEventListener("change", updateAppearance);
  hairColor.addEventListener("change", updateAppearance);
  beardStyle.addEventListener("change", updateAppearance);

  continueButton.addEventListener("click", function () {
    const result = checkName();
    if (result.kind === "blocked" || result.kind === "empty") return;
    if (result.kind === "unknown") {
      if (!window.confirm(UNKNOWN_MESSAGE)) return;
      setFeedback(continueFeedback, "Continuing without a patron saint.", "quiet");
      return;
    }
    setFeedback(continueFeedback,
      "Character preview ready. " + (result.patron ? "Assigned patron " + result.patron.name + "." : ""),
      "success");
  });

  updateAppearance();
  checkName();
  const count = (data.significantNames || []).length;
  document.getElementById("data-status").textContent = count
    ? count + " names loaded from the local data bundle."
    : "Name data not generated yet. Run generate_character_creator_data.py.";
})();
