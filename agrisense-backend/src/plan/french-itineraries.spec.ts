import { frenchTemplate } from "./french-itineraries";
import {
  TechnicalItineraryTemplate,
  onionTemplate,
  potatoTemplate,
  squashPumpkinTemplate,
  squashZucchiniTemplate,
  technicalItineraryTemplates,
  tomatoTemplate,
} from "./technical-itinerary.templates";

const at = (date: string) => new Date(`${date}T00:00:00Z`);

function harvest(template: TechnicalItineraryTemplate, setup: string) {
  const operation = frenchTemplate(template, at(setup)).operations.find(
    (item) => item.category === "récolte",
  )!;
  return [operation.startOffset!, operation.targetOffset, operation.endOffset!]
    .map((days) => new Date(at(setup).getTime() + days * 86_400_000))
    .map((date) => date.toISOString().slice(0, 10));
}

describe("Calendriers français", () => {
  it.each([
    // Primeur : 90 à 120 jours. Conservation : récolte d'août à octobre.
    [potatoTemplate, "2027-03-01", "2027-05-30", "2027-06-29"],
    [potatoTemplate, "2027-05-05", "2027-09-02", "2027-10-22"],
    // Plantation mi-mai dans le Sud-Est : de mi-juillet à fin août.
    [tomatoTemplate, "2027-05-15", "2027-07-19", "2027-09-02"],
    // Semis de mars, récolte dans la deuxième quinzaine d'août.
    [onionTemplate, "2027-03-10", "2027-08-07", "2027-09-11"],
    [onionTemplate, "2027-04-05", "2027-07-20", "2027-08-18"],
    // Oignon blanc repiqué à la mi-octobre, vendu d'avril à juin.
    [onionTemplate, "2027-10-15", "2028-04-12", "2028-06-11"],
    [squashZucchiniTemplate, "2027-05-15", "2027-07-02", "2027-09-02"],
    [squashPumpkinTemplate, "2027-05-22", "2027-08-25", "2027-10-09"],
  ])("place la récolte à la bonne saison (%#)", (template, setup, from, to) => {
    const [start, target, end] = harvest(template, setup);
    expect(start).toBe(from);
    expect(end).toBe(to);
    expect(target > start && target < end).toBe(true);
  });

  it("choisit la conduite d'après la date de mise en place", () => {
    const names = (date: string) =>
      frenchTemplate(onionTemplate, at(date)).operations.map(
        (item) => item.name,
      );
    expect(names("2027-03-10")).toContain("Semis direct au champ");
    expect(names("2027-04-10")).toContain("Repiquage au champ");
    expect(names("2027-10-10")).not.toContain("Soulevage à la tombaison");
  });

  it("garde des dates cohérentes pour toute l'année", () => {
    for (const template of technicalItineraryTemplates) {
      for (let month = 1; month <= 12; month++) {
        const date = at(`2027-${String(month).padStart(2, "0")}-12`);
        const french = frenchTemplate(template, date);
        const codes = french.operations.map((item) => item.operationCode);
        expect(new Set(codes).size).toBe(codes.length);
        expect(french.note).toContain("Calendrier français");
        for (const item of french.operations) {
          expect(item.startOffset ?? item.targetOffset).toBeLessThanOrEqual(
            item.targetOffset,
          );
          expect(item.endOffset ?? item.targetOffset).toBeGreaterThanOrEqual(
            item.targetOffset,
          );
        }
        const last = french.operations[french.operations.length - 1];
        expect(last.category).toBe("récolte");
      }
    }
  });
});
