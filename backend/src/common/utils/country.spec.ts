import { countryCode, countrySettings, isPhone, normalizePhone,
  phoneCandidates,
} from "./country";

describe("pays du compte", () => {
  it("garde le Maroc pour les comptes qui n'ont rien choisi", () => {
    expect(countryCode(undefined)).toBe("MA");
    expect(countryCode(null)).toBe("MA");
    expect(countryCode("fr")).toBe("FR");
    expect(countrySettings("FR").currency).toBe("€");
    expect(countrySettings(undefined).currency).toBe("MAD");
  });

  it("ecrit le numero au format du pays", () => {
    expect(normalizePhone("06 12 34 56 78", "MA")).toBe("+212612345678");
    expect(normalizePhone("06.12.34.56.78", "FR")).toBe("+33612345678");
    expect(normalizePhone("212612345678", "MA")).toBe("+212612345678");
    expect(normalizePhone("33612345678", "FR")).toBe("+33612345678");
    expect(normalizePhone("0033 6 12 34 56 78", "FR")).toBe("+33612345678");
    expect(normalizePhone("+33 (0)6 12 34 56 78", "FR")).toBe("+33612345678");
  });

  it("garde un numero etranger", () => {
    expect(normalizePhone("+34 612 345 678", "FR")).toBe("+34612345678");
    expect(normalizePhone("+212 6 12 34 56 78", "FR")).toBe("+212612345678");
  });

  it("refuse ce qui n'est pas un numero", () => {
    expect(isPhone("+33612345678")).toBe(true);
    expect(isPhone("bonjour")).toBe(false);
    expect(isPhone("123")).toBe(false);
  });
});

describe("phoneCandidates", () => {
  it("cherche un numero local dans les deux pays", () => {
    expect(phoneCandidates("06 12 34 56 78")).toEqual([
      "0612345678",
      "+212612345678",
      "+33612345678",
    ]);
  });

  it("garde le pays d'un numero international", () => {
    expect(phoneCandidates("+33 (0)6 12 34 56 78")).toContain("+33612345678");
    expect(phoneCandidates("00212 612-345-678")).toContain("+212612345678");
    expect(phoneCandidates("+212612345678")).toEqual(["+212612345678"]);
  });

  it("ne prend ni un e-mail ni un nom pour un numero", () => {
    expect(phoneCandidates("sami@essai.test")).toEqual([]);
    expect(phoneCandidates("Sami Essai")).toEqual([]);
    expect(phoneCandidates("12")).toEqual([]);
  });
});
