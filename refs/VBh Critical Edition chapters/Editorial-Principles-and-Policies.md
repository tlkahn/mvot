## Editorial Principles and Policies

The present edition establishes the text of the *Vijñānabhairava* through a combination of stemmatic analysis and philological judgment, guided by the manuscript relationships revealed through Neighbor-Joining phylogenetic reconstruction and contamination analysis. The methodology incorporates Neo-Lachmannian safeguards developed in response to Bédier's critique of the common-error method, following the synthesis presented in @Trovato2017Bedier.

### Methodological Framework

*Neo-Lachmannian principles.* The stemmatic analysis applies the following methodological safeguards:

1. **Parsimonious error selection**: Only genuinely monogenetic errors—unlikely to arise independently in multiple scribes—are treated as probative for establishing manuscript relationships. Polygenetic variants (visual confusions of similar akṣaras, anusvāra regularization, sandhi normalization) are downweighted or excluded from phylogenetic calculations.

2. **Diffraction detection**: Following Contini's insight, loci where all manuscripts innovate differently with no clear majority suggest difficulty in the archetype itself. Such "latent errors" are invisible to single-manuscript editing but become apparent through systematic collation.

3. **Contamination as expected**: Sanskrit manuscript traditions routinely exhibit horizontal transmission. NeighborNet analysis serves as the *primary* visualization to assess reticulation, not merely as a fallback when tree-building fails.

4. **Fractional majorities**: A two-branched stemma does not automatically entail 50/50 deadlock. Where branches subdivide unevenly, fractional majorities (e.g., 75% vs. 25%) can still be calculated and inform editorial decisions.

5. **Decimation awareness**: Per @Weitzman1987Evolution and @GuidiFindoriTrovato2004Bipartiti, bifid stemmata do not prove editorial bias but may reflect high manuscript loss (70–95% for tantric traditions). The present stemma represents surviving witnesses only, not the complete original tradition.

6. **Working hypothesis**: Per @Contini1970Critique, every critical edition is provisional. The stemma is subject to revision upon discovery of new witnesses or re-examination of variants here judged insignificant.

### The Stemmatic Foundation

Collation of eighty-four *loci critici* across seventeen witnesses yields a tree rooted by the philologically reconstructed Ancestor (Ω), representing the *constitutio textus* derived from evaluation of individual variants. The analysis identifies four transmission groups:

- **α** — {ms:B} (distance 0.074), {ms:N_A276_14} (distance 0.333): the primary branch; {ms:B} is the most faithful witness to the archetype in terms of textual fidelity, while {ms:N_A276_14} is extensively lacunose (only 15 of 84 loci readable)
- **β** — {ms:S7716} (distance 0.107): an independent early branch with 100% coverage, second only to {ms:B} in fidelity to the archetype
- **γ¹** — {ms:G} (0.119), {ms:S1491} (0.143), {ms:S1328} (0.155), {ms:S1661} (0.155): a tight sub-clade sharing specific innovations; {ms:G} is the most reliable γ witness
- **γ²** — {ms:S617} (0.238), {ms:B28} (0.286), {ms:S779} (0.310), {ms:S999} (0.310), {ms:S2145} (0.214), {ms:A9} (0.250), {ms:S1409} (0.226), {ms:IM127} (0.373), {ms:C} (0.262), {ms:C4245} (0.357): the remaining witnesses, substantially more divergent from the archetype

*Topology interpretation.* The four-family stemma reflects the seventeen surviving witnesses. Given estimated decimation rates of 70–95% for Sanskrit tantric manuscripts, the original tradition may have comprised 57–340 manuscripts. The archetype (Ω) is a logical construct—the most parsimonious hypothesis accounting for the distribution of errors—not a historical manuscript whose readings represent the author's *ipsissima verba*.

### Witness Hierarchy

Agreement analysis against the reconstructed Ancestor establishes witness reliability:

- *Excellent* (>90%): {ms:B} (92.6%)
- *Limited data*: {ms:N_A276_14} (66.7% of 15 extant loci; 82.1% lacunose)
- *Good* (80–90%): {ms:S7716} (89.3%), {ms:G} (88.1%), {ms:S1491} (85.7%), {ms:S1328} (84.5%), {ms:S1661} (84.5%)
- *Fair* (70–80%): {ms:S2145} (78.6%), {ms:S1409} (77.4%), {ms:S617} (76.2%), {ms:A9} (75.0%), {ms:C} (73.8%), {ms:B28} (71.4%)
- *Distant* (<70%): {ms:S779} (69.0%), {ms:S999} (69.0%), {ms:C4245} (64.3%), {ms:IM127} (62.7%)

### Base Manuscript Selection

Following Neo-Lachmannian *manoscritto base* protocol, the edition selects a primary witness based on combined criteria of textual fidelity and completeness. Rather than eclectically reconstructing readings from across the stemma, the base manuscript provides the default text; other witnesses are consulted only where the base manuscript contains manifest errors or lacunae.

*Selection criteria applied:*
1. **Stemmatic position**: Proximity to the archetype
2. **Completeness**: Minimal lacunae
3. **Consistency**: Fewer corrections, stable hand
4. **Linguistic value**: Preservation of archaic or *aiśa* forms

*Weighting*: Fidelity (60%) + Completeness (40%)

| Witness | Distance to Ω | Completeness | Combined Score |
|---------|---------------|--------------|----------------|
| {ms:S7716} | 0.107 | 100% | 0.934 |
| {ms:B} | 0.074 | 81% (16 lacunae) | 0.924 |
| {ms:G} | 0.119 | 100% | 0.929 |

**Recommended base manuscript: {ms:S7716}** (β family)

While {ms:B} exhibits the shortest distance to the archetype (0.074 vs. 0.107), its sixteen lacunae reduce its utility as a continuous base text. {ms:S7716} offers optimal combination of fidelity and completeness. Departures from {ms:S7716} are documented in the apparatus with explicit justification.

*Alternative procedure*: For passages where {ms:S7716} is manifestly erroneous, priority passes to {ms:B} (where extant), then to the γ¹ sub-family, particularly {ms:G}.

### Diffraction Analysis (Latent Errors)

Systematic collation reveals two *loci* exhibiting diffraction—where multiple manuscripts innovate differently with no clear majority, suggesting objective difficulty in the archetype:

1. **VBT 1.11 *cāsau***: Three distinct readings among seventeen witnesses, maximum agreement 47%. The divergence suggests the archetype itself may have been unclear or corrupt at this point.

2. **VBT 1.18 *śaktimator yadvad***: Four distinct readings, maximum agreement 47%. This *locus* warrants special attention in the apparatus and may require conjectural emendation or explicit acknowledgment of uncertainty.

These diffraction sites are marked in the apparatus with the signum **†** and discussed in the notes. A Bédierian editor, confined to one manuscript, could not detect such latent errors; only systematic collation across all witnesses reveals the underlying difficulty.

### Fractional Majority Analysis

For contested readings, the edition calculates actual witness distribution rather than assuming binary deadlock:

- **Clear majority** (≥75% support): Reading adopted with confidence
- **Fractional majority** (60–75%): Reading adopted with note
- **Open** (50–60%): Base manuscript reading retained; alternatives documented in apparatus

This approach acknowledges that even in a four-family stemma, uneven subdivision of branches can yield fractional majorities that inform editorial decisions.

### Contamination

NeighborNet analysis—used as the *primary* visualization per Neo-Lachmannian method—reveals reticulation patterns suggesting horizontal transmission in several witnesses. Nearest-neighbor analysis flags possible contamination in {ms:B28}, {ms:S779}, {ms:S999}, and {ms:B} itself—the latter likely reflecting consultation of multiple exemplars by a careful scribe rather than textual deterioration.

The contamination signal is detected when a witness's nearest neighbors belong to unrelated manuscript families:

- **{ms:B28}**: Its three closest neighbors are {ms:B} (α, distance 0.29), {ms:S779} (γ², distance 0.30), and {ms:S7716} (β, distance 0.31)—witnesses from three different families, suggesting cross-consultation.
- **{ms:S779}** and **{ms:S999}**: These γ² witnesses show proximity to witnesses outside their family ({ms:S617}, {ms:IM127}, {ms:A9}), indicating possible horizontal transmission within the broader γ tradition.
- **{ms:B} (Baramulla)**: Despite being the most faithful to the archetype, {ms:B} shows affinity with both {ms:N_A276_14} (its α family member) and {ms:G} (γ¹), possibly reflecting a scribe who corrected against a γ¹ exemplar.

Where contaminated witnesses preserve readings that agree with the primary α/β tradition against γ², such readings receive careful consideration as potential survivals of authentic material through lateral transmission.

### Principles of Textual Constitution

The edition follows these hierarchical criteria:

1. Agreement of α + β against γ is strongly probative of the archetypal reading
2. Agreement of α + γ¹ against γ² suggests the reading antedates the γ² divergence
3. Where families divide, preference follows: (a) *lectio difficilior*, (b) grammatical correctness according to Pāṇinian standards or documented Aiśa usage, (c) conformity with Kashmir Śaiva technical vocabulary as attested in parallel texts, (d) metrical considerations
4. Singular readings in γ² witnesses are treated as innovations unless supported by doctrinal or intertextual evidence
5. At diffraction sites, conjectural emendation is considered where no transmitted reading is satisfactory

### Illustrative Examples from the Collation

- **VBT 1.21 *ca***: {ms:B} (α), {ms:S7716} (β), and the γ¹ witnesses ({ms:G}, {ms:S1328}, {ms:S1491}, {ms:S1661}) unanimously read *ca*, while γ² witnesses {ms:S779}, {ms:S999}, {ms:A9}, {ms:S1409}, {ms:IM127}, and {ms:C} omit the particle. The agreement of α + β + γ¹ against γ² confirms the archetypal reading and exposes a shared γ² innovation.

- **VBT 1.18 *śaktimator yadvad***: A diffraction site. The archetype reading is preserved in {ms:B} (α), {ms:S7716} (β), and γ¹ witnesses, while γ² manuscripts fragment into multiple variants. The low maximum agreement (47%) suggests difficulty in the archetype itself.

- **VBT 1.14 *vyapadeṣṭum aśakyā sāv akathyā***: This locus exhibits maximum variation (seven distinct readings across witnesses), yet the archetype reading is preserved in {ms:B} (α), {ms:S7716} (β), and the γ¹ core ({ms:G}, {ms:S1328}, {ms:S1491}, {ms:S1661}). The γ² witnesses fragment into multiple independent corruptions, illustrating how a difficult phrase (*lectio difficilior*) generates diverse simplifications in less careful transmission lines.

- **VBT 1.2 *kalāmayam* / *kalāvaram***: Here the γ¹ witnesses and β agree on the archetype reading against both the α witness {ms:N_A276_14} (which reads differently) and several γ² witnesses. This demonstrates that no single family is uniformly superior: even α occasionally errs where γ¹ + β preserve the original.

### The Apparatus Criticus

The positive apparatus records:

- All readings of α and β witnesses at every *locus criticus*
- γ¹ readings where they diverge from the adopted text
- γ² readings only where they preserve potentially authentic variants or illustrate significant transmission patterns
- Diffraction sites marked with **†** and discussed in notes
- Conjectures, whether adopted or rejected, with attribution

Witnesses are cited in family order (α → β → γ¹ → γ²), with agreement indicated by family siglum where unanimous. The notation *rell.* ("the rest") designates agreement of all uncited witnesses.

*Sample apparatus entry* (VBT 1.21cd):

> **21c** *ca*] om. {ms:S779} {ms:S999} {ms:A9} {ms:S1409} {ms:IM127} {ms:C}

This records that the particle *ca* (present in {ms:B}, {ms:S7716}, γ¹, and remaining γ² witnesses) is omitted by six γ² manuscripts. The unanimity of α + β + γ¹ against this subset of γ² confirms *ca* as the archetypal reading.

*Sample diffraction entry* (VBT 1.11):

> **11b** †*cāsau*†] *cāsau* {ms:B} {ms:S7716} {ms:G} {ms:S1328} {ms:S1491} {ms:S1661} : *cāso* {ms:S617} {ms:B28} : *cāsav* {ms:S779} {ms:S999} *rell.* — *Locus incertus*: three distinct readings, no clear majority (max. 47%). Adopted reading follows α + β + γ¹ agreement.

### Orthographic Normalization

The edition normalizes:

- *Visarga* before sibilants: *-ḥ ś-* → *-ś ś-* (with original forms noted in apparatus where potentially significant)
- Anusvāra before class consonants: *ṃ* → class nasal
- Gemination of consonants following *r*: preserved where metrically required, normalized elsewhere

Śāradā-specific orthographic features (e.g., *jñ* for *jn*, distinctive conjunct forms) are silently regularized to standard Devanagari conventions.

### Treatment of Lacunae

Lacunose passages are reconstructed where possible from agreement of non-lacunose witnesses, with reconstructed text enclosed in angle brackets ⟨ ⟩. The apparatus notes which witnesses are defective at each point.

Since the recommended base manuscript {ms:S7716} has 100% coverage, lacuna reconstruction is required only when consulting secondary witnesses. Where {ms:B} (the most faithful witness by distance) is lacunose, readings are supplied from {ms:S7716} or the γ¹ family, with documentation in the apparatus.

The extensive lacunae in {ms:N_A276_14} (82.1% missing) limit its utility to the fifteen *loci* where it provides readings, though these gain significance from its membership in the primary α family.

### Commentary Integration

Readings presupposed by the commentaries of Śiva Upādhyāya ({ms:S1328}, {ms:S1661}, {ms:S7716}), Vallabhadeva ({ms:S2145}), and the witness attributed to Kṣemarāja ({ms:S1491}) are noted where they bear on textual decisions. Commentary *lemmata* provide indirect evidence for readings that may predate the extant manuscript witnesses.

---

### Epistemological Status of this Edition

Per @Contini1970Critique, every critical edition is a *working hypothesis*. The stemma and text presented here represent the most parsimonious account of the surviving transmission, subject to revision upon:

- Discovery of new witnesses
- Re-examination of variants here judged insignificant
- New evidence regarding provenance or dating
- Identification of additional diffraction sites

The archetype (Ω) is a logical construct. Readings attributed to Ω are those most economically explaining the surviving transmission—not necessarily the author's original words, which may have been lost or corrupted even before the archetype stage.

---

### Information Required for Completion of Editorial Policies

Several categories of data would strengthen the stemmatic analysis and refine the editorial methodology:

*Expansion of the collation base.* The current eighty-four *loci critici* fall below the recommended minimum of 100–300 for reliable phylogenetic analysis. Systematic collation of additional variant passages—particularly from the *dhāraṇā* sections (verses 24–138) where doctrinal terminology creates opportunities for meaningful variation—would increase statistical confidence in family assignments.

*Dating evidence.* No witness in the current collation preserves a dated colophon. Paleographic analysis of the Śāradā manuscripts, cross-referenced with dated exemplars from the same scriptoria, would permit relative chronology within the Kashmiri transmission. The relationship between manuscript age and textual fidelity cannot be assessed without this data.

*The KSTS exemplar(s).* The edition underlying the Kashmir Series of Texts and Studies publication has not been independently collated. Identification of the specific manuscript(s) used by the KSTS editors, and their relationship to the Srinagar witnesses, would clarify whether the KSTS readings represent an independent tradition or derive from witnesses already in the collation.

*South Indian transmission.* The absence of witnesses in Grantha, Telugu, or Malayalam scripts leaves open the question of whether a distinct southern recension exists. Even negative evidence (confirming that southern manuscripts, if extant, derive from the Kashmiri tradition) would be valuable.

*Contamination directionality.* The nearest-neighbor analysis identifies witnesses with possible contamination but does not determine the direction of borrowing. Detailed examination of specific variant clusters in {ms:B28}, {ms:S779}, and {ms:S999} might reveal whether contamination flows from γ¹ into γ², or vice versa.

*Commentary-mūla correlation.* Systematic comparison of *mūla* readings in commentary-bearing manuscripts against the bare text witnesses would establish whether commentators worked from the same textual tradition or represent independent access to earlier exemplars.

*Scribal identification.* The named scribe Sundarkantha ({ms:S1491}) and the attributed commentators provide starting points for prosopographic research that might illuminate the social context of transmission in post-medieval Kashmir.

---

### Methodological Citations

The Neo-Lachmannian framework applied in this edition draws on:

- @Trovato2017Bedier
- @Contini1970Critique
- @Weitzman1987Evolution
- @GuidiFindoriTrovato2004Bipartiti
