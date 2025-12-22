# Stemmatological Analysis of Vijñānabhairava Manuscripts

A practical guide to using R's `stemmatology` package for building a stemma codicum from approximately 20 VBh witnesses.

---

## 1. Environment Setup

### Install Required Packages

```r
install.packages("stemmatology")
install.packages("ape")          # for phylogenetic tree manipulation
install.packages("phangorn")     # additional phylogenetic tools
install.packages("igraph")       # network visualization
install.packages("ggplot2")      # plotting

library(stemmatology)
library(ape)
library(phangorn)
library(igraph)
```

---

## 2. Preparing Your Collation Data

### 2.1 Data Structure

The fundamental input is a **collation matrix**:
- **Rows** = variant passages (loci critici)
- **Columns** = witnesses (manuscripts)
- **Cells** = readings encoded as integers or characters

Example structure for VBh:

| locus      | K1  | K2  | K3  | J1  | D1  | D2  | ... |
|------------|-----|-----|-----|-----|-----|-----|-----|
| 1.3a       | 1   | 1   | 2   | 1   | 2   | 2   | ... |
| 1.3b       | 1   | 2   | 1   | 1   | 1   | 2   | ... |
| 1.5c       | 1   | 1   | 1   | 2   | 2   | 2   | ... |
| ...        | ... | ... | ... | ... | ... | ... | ... |

### 2.2 Encoding Conventions

For each variant location, assign integers to distinct readings:

```
# Example: VBh 24cd
# Reading 1: nirodhikā (K1, K2, J1)
# Reading 2: nirodhakam (D1, D2, D3)
# Reading 3: nirodhinī (corrupt, single witness)

locus "24cd_nirodhika": K1=1, K2=1, J1=1, D1=2, D2=2, D3=2, X=3
```

**Important conventions**:
- Use `NA` for lacunae, illegible passages, or missing folios
- Use `0` for passages where a witness is entirely absent
- Be consistent: the same reading across loci should ideally use the same number where meaningful, but each locus is independent

### 2.3 Creating the Collation CSV

Create a file `vbh_collation.csv`:

```csv
locus,K1,K2,K3,J1,J2,D1,D2,D3,D4,N1,N2,N3,B1,B2,S1,S2,S3,G1,G2,M1
1.3a_vikaara,1,1,1,2,2,1,1,2,2,1,1,1,2,2,1,1,2,1,2,1
1.5b_sthiti,1,1,2,1,1,1,2,1,1,1,1,1,1,1,2,2,1,1,1,1
2.1c_bindu,1,1,1,1,1,2,2,2,2,1,1,1,2,2,1,1,1,1,1,2
...
```

### 2.4 Selecting Significant Variants

Not all variants are stemmatically significant. **Exclude**:
- Orthographic variants (anusvāra/class nasal, visarga sandhi)
- Obvious scribal corrections visible in the MS
- Variants that could arise independently (polygenetic errors)

**Include**:
- Substantive lexical variants
- Omissions (particularly of full pādas or verses)
- Transpositions
- Significant grammatical variants (especially those affecting meaning)
- Readings shared by subgroups that are unlikely to arise independently

A good rule: aim for **100–300 significant variants** for 20 witnesses.

---

## 3. Loading and Validating Data

```r
# Load collation data
collation <- read.csv("vbh_collation.csv", row.names = 1)

# Check dimensions
dim(collation)
# Expected: ~100-300 rows (loci), 20 columns (witnesses)

# View first few entries
head(collation)

# Check for issues
summary(collation)

# Count NA values per witness (lacunae)
colSums(is.na(collation))

# Count variants per locus
apply(collation, 1, function(x) length(unique(na.omit(x))))
```

### Handling Lacunae

If a manuscript has extensive lacunae, decide whether to:
1. Exclude it from primary analysis and position it afterward
2. Use only the portions where it survives

```r
# Check coverage per witness
coverage <- colSums(!is.na(collation)) / nrow(collation) * 100
print(coverage)

# Consider excluding witnesses with <50% coverage for initial analysis
# or handle them separately
```

---

## 4. Distance-Based Analysis (Exploratory)

Before building a stemma, explore the relationships:

### 4.1 Compute Distance Matrix

```r
# Simple disagreement distance
dist_matrix <- VL_distances(collation, method = "hamming")

# View as matrix
as.matrix(dist_matrix)
```

### 4.2 Neighbor-Joining Tree (Exploratory)

```r
# Build NJ tree
nj_tree <- nj(dist_matrix)

# Plot
plot(nj_tree, type = "unrooted", cex = 0.8)
title("VBh Witnesses: Neighbor-Joining Tree (Exploratory)")

# Save to file
pdf("vbh_nj_tree.pdf", width = 12, height = 10)
plot(nj_tree, type = "phylogram", cex = 0.8)
dev.off()
```

**Note**: NJ trees are **undirected** and don't indicate which readings are original. They show clustering but not transmission direction. Use this for initial exploration only.

---

## 5. PCC Method (Camps-Cafiero)

The PCC (Poole-Camps-Cafiero) method attempts to establish **directionality**—which witness is likely the ancestor vs. descendant.

### 5.1 Basic PCC Analysis

```r
# Run PCC analysis
pcc_results <- PCC(collation)

# View summary
summary(pcc_results)

# Examine the database of relationships
pcc_results$database
```

### 5.2 Understanding PCC Output

The `database` contains pairwise comparisons:
- **A → B**: Evidence that A is ancestral to B
- **Conflicts**: Where evidence is contradictory (possible contamination)

```r
# Get the edgelist of directed relationships
edges <- pcc_results$database

# Filter for strong relationships (adjust threshold as needed)
strong_edges <- edges[edges$strength > 0.7, ]
```

### 5.3 Build PCC Stemma

```r
# Generate stemma
pcc_stemma <- PCC.Stemma(pcc_results)

# Plot
plot(pcc_stemma)

# For more control, extract as igraph object
stemma_graph <- graph_from_edgelist(
  as.matrix(pcc_stemma$edges[, c("from", "to")]),
  directed = TRUE
)
plot(stemma_graph, 
     vertex.size = 20, 
     vertex.label.cex = 0.8,
     edge.arrow.size = 0.5,
     main = "VBh Stemma (PCC Method)")
```

---

## 6. Handling Contamination

Sanskrit manuscript traditions often show contamination (scribes consulting multiple exemplars). The `stemmatology` package offers tools for this.

### 6.1 Detect Conflicting Signals

```r
# Check for conflicting edges in PCC
conflicts <- PCC.conflicts(pcc_results)
print(conflicts)
```

### 6.2 Exploratory Network (NeighborNet)

When contamination is heavy, a network visualization is more honest than a tree:

```r
library(phangorn)

# Convert to phyDat object
phy_data <- phyDat(as.matrix(collation), type = "USER", 
                   levels = as.character(0:9))

# Compute NeighborNet
nnet <- neighborNet(dist_matrix)

# Plot
plot(nnet, "2D", cex = 0.7)
title("VBh Witnesses: NeighborNet (showing reticulation)")
```

Reticulate (web-like) structures indicate contamination between branches.

### 6.3 Annotating Contamination in Your Edition

Where you detect contamination, note it in your apparatus:

```
24cd nirodhikā] K1 K2 K3 J1 (cf. TSBh 15.34); nirodhakam D1 D2 D3 (contam. ex N?); 
     nirodhikāṃ N1 N2 (haplography)
```

---

## 7. Rooting the Stemma

Stemmatic analysis produces unrooted trees/networks. To root:

### 7.1 Using an Outgroup

If you have a **testimonium** (quotation in a commentary like Kṣemarāja's or Abhinavagupta's) or a related text:

```r
# Add outgroup to your collation
# E.g., readings from Kṣemarāja's commentary citations

# Then root the tree
rooted_tree <- root(nj_tree, outgroup = "Ks_citations", resolve.root = TRUE)
plot(rooted_tree)
```

### 7.2 Internal Criteria

Without an outgroup, apply philological judgment:
- **Lectio difficilior**: harder readings are likely original
- **Parallel passages**: readings confirmed by Tantrasadbhāva, Svacchandatantra, etc.
- **Grammatical considerations**: *aiśa* forms may be original, "corrected" to classical forms by later scribes

Document your reasoning when you select the root/archetype position.

---

## 8. Generating Apparatus-Ready Output

### 8.1 Identify Manuscript Families

From your stemma, identify major branches:

```r
# If using igraph
# Find communities/clusters
clusters <- cluster_walktrap(as.undirected(stemma_graph))
membership(clusters)

# Assign sigla to families
# e.g., α = {K1, K2, K3}, β = {D1, D2, D3, D4}, γ = {J1, J2, N1, N2}
```

### 8.2 Create Family Sigla Table

```markdown
| Family | Witnesses | Characteristics |
|--------|-----------|-----------------|
| α      | K1 K2 K3  | Kashmiri recension; preserves *aiśa* forms |
| β      | D1 D2 D3 D4 | Deccani transmission; frequent Sanskritization |
| γ      | J1 J2 N1 N2 | Jaipur-Nepali group; some unique readings |
| δ      | B1 B2     | Bengali transmission; late, contaminated |
```

### 8.3 Export for LaTeX

```r
# Export stemma edges for TikZ
write.csv(pcc_stemma$edges, "stemma_edges.csv", row.names = FALSE)

# Or generate DOT format for Graphviz
write_graph(stemma_graph, "vbh_stemma.dot", format = "dot")
```

Then render with `dot` or convert to TikZ:

```bash
dot -Tpdf vbh_stemma.dot -o vbh_stemma.pdf
```

---

## 9. Validation and Iteration

### 9.1 Check Against Known Relationships

If you know (from colophons, provenance) that certain MSS are related:
- Do they cluster together in your stemma?
- If not, investigate: contamination? data entry error?

### 9.2 Sensitivity Analysis

```r
# Remove some loci and re-run
subset_collation <- collation[sample(nrow(collation), 0.8 * nrow(collation)), ]
pcc_subset <- PCC(subset_collation)

# Compare with full analysis
# Stable relationships should persist
```

### 9.3 Add Witnesses Incrementally

For fragmentary or uncertain witnesses:
1. Build stemma from your best, most complete witnesses
2. Add fragmentary witnesses afterward and see where they attach

---

## 10. Documenting Your Stemma

For your critical edition, include:

1. **Stemma diagram** (as figure)
2. **List of witnesses** with descriptions, dates, provenance
3. **Methodology note** explaining:
   - How variants were selected
   - Which method(s) used (PCC, NJ, etc.)
   - How contamination was handled
   - Basis for rooting
4. **Limitations**: acknowledge uncertainty, especially for:
   - Witnesses with lacunae
   - Branches with conflicting evidence
   - The archetype reconstruction

---

## 11. Complete Workflow Script

```r
# vbh_stemma_analysis.R
# Stemmatological analysis of Vijñānabhairava manuscripts

library(stemmatology)
library(ape)
library(phangorn)
library(igraph)

# === 1. Load data ===
collation <- read.csv("vbh_collation.csv", row.names = 1)
cat("Loaded", nrow(collation), "loci across", ncol(collation), "witnesses\n")

# === 2. Data validation ===
coverage <- colSums(!is.na(collation)) / nrow(collation) * 100
print(round(coverage, 1))

# === 3. Distance matrix ===
dist_matrix <- VL_distances(collation, method = "hamming")

# === 4. Exploratory NJ tree ===
nj_tree <- nj(dist_matrix)
pdf("output/vbh_nj_exploratory.pdf", width = 12, height = 10)
plot(nj_tree, type = "phylogram", cex = 0.8, main = "VBh NJ Tree (Exploratory)")
dev.off()

# === 5. PCC analysis ===
pcc_results <- PCC(collation)
pcc_stemma <- PCC.Stemma(pcc_results)

# === 6. Stemma visualization ===
pdf("output/vbh_stemma_pcc.pdf", width = 14, height = 10)
plot(pcc_stemma, main = "VBh Stemma (PCC Method)")
dev.off()

# === 7. NeighborNet for contamination ===
phy_data <- phyDat(as.matrix(collation), type = "USER", 
                   levels = as.character(0:9))
nnet <- neighborNet(dist_matrix)
pdf("output/vbh_neighbornet.pdf", width = 12, height = 12)
plot(nnet, "2D", cex = 0.7)
title("VBh NeighborNet")
dev.off()

# === 8. Export ===
write.csv(as.matrix(dist_matrix), "output/vbh_distance_matrix.csv")
cat("Analysis complete. Check output/ directory.\n")
```

---

## Appendix A: Witness Sigla Conventions

Suggested sigla system for VBh:

| Siglum | Manuscript | Repository | Date (approx.) |
|--------|------------|------------|----------------|
| K1     | Kashmir MS 1 | ORL Srinagar | 17th c. |
| K2     | Kashmir MS 2 | ... | ... |
| D1     | Deccan MS 1 | BORI Pune | ... |
| J1     | Jaipur MS 1 | ... | ... |
| N1     | Nepalese MS 1 | NAK | ... |
| ... | ... | ... | ... |

---

## Appendix B: Troubleshooting

**Problem**: PCC returns no directed edges  
**Solution**: Check that you have genuine variants, not just noise. Increase loci count.

**Problem**: Too much conflict/reticulation  
**Solution**: Heavy contamination. Present as network, not tree. Identify "core" witnesses less affected.

**Problem**: Witness clustering doesn't match expected groupings  
**Solution**: Re-examine collation for data entry errors. Check that variants are significant.

**Problem**: Memory issues with large matrices  
**Solution**: For >300 loci or >50 witnesses, consider subsampling or using external tools (e.g., PAUP*, SplitsTree).

---

## References

- Camps, J.-B. & Cafiero, F. (2015). "Stemmatology: An R Package for the Computer-Assisted Analysis of Textual Traditions"
- Maas, P. (1958). *Textual Criticism*. Trans. B. Flower. Oxford.
- West, M. L. (1973). *Textual Criticism and Editorial Technique*. Teubner.
- Sanderson, A. (2007). "The Śaiva Exegesis of Kashmir." *Mélanges tantriques*.

---

*Document prepared for VBh critical edition project.*
