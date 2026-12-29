import { lookup, LookupAddress, LookupOptions } from "node:dns";
import { Agent as HttpAgent } from "node:http";
import { Agent as HttpsAgent } from "node:https";
import { BlockList, isIP } from "node:net";

/**
 * L'adresse d'un service de capteurs est saisie par l'utilisateur, et c'est le
 * serveur qui l'appelle. En ligne, elle ne doit pas permettre d'atteindre le
 * reseau interne de l'hebergeur.
 */
const INTERNAL = new BlockList();
for (const [network, prefix] of [
  ["0.0.0.0", 8],
  ["10.0.0.0", 8],
  ["100.64.0.0", 10],
  ["127.0.0.0", 8],
  ["169.254.0.0", 16],
  ["172.16.0.0", 12],
  ["192.168.0.0", 16],
  ["224.0.0.0", 3],
] as const) {
  INTERNAL.addSubnet(network, prefix, "ipv4");
}
for (const [network, prefix] of [
  ["::", 127],
  ["64:ff9b::", 96],
  ["fc00::", 7],
  ["fe80::", 10],
  ["ff00::", 8],
] as const) {
  INTERNAL.addSubnet(network, prefix, "ipv6");
}

export const isInternalAddress = (address: string) =>
  INTERNAL.check(address, isIP(address) === 6 ? "ipv6" : "ipv4");

const refused = () => new Error("Cette adresse n’est pas accessible.");

/** Refuse une adresse ecrite en chiffres qui mene au reseau interne. */
export function assertPublicHost(hostname: string) {
  const host = hostname.replace(/^\[|\]$/g, "");
  if (isIP(host) && isInternalAddress(host)) throw refused();
}

/** Resolution de nom qui refuse les noms menant au reseau interne. */
function publicLookup(
  hostname: string,
  options: LookupOptions,
  callback: (
    error: Error | null,
    address?: string | LookupAddress[],
    family?: number,
  ) => void,
) {
  lookup(hostname, options, (error, address, family) => {
    if (error) return callback(error);
    const found = Array.isArray(address)
      ? address.map((entry) => entry.address)
      : [address as string];
    if (found.some(isInternalAddress)) return callback(refused());
    callback(null, address, family);
  });
}

const agentOptions = { lookup: publicLookup as any };

/** Reglages axios d'un appel vers une adresse saisie par l'utilisateur. */
export const PUBLIC_ONLY = {
  httpAgent: new HttpAgent(agentOptions),
  httpsAgent: new HttpsAgent(agentOptions),
  proxy: false as const,
  maxRedirects: 3,
  beforeRedirect: (options: Record<string, any>) =>
    assertPublicHost(String(options.hostname)),
};
