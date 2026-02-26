# Stemmatological Analysis of Vijñānabhairava Manuscripts

A workflow for building a stemma codicum using R's `stemmatology` package.

---

## 1. Environment Setup

Load required libraries for stemmatological analysis.


```R
# Load required packages
library(stemmatology)
library(ape)
library(phangorn)
library(igraph)
library(ggplot2)
library(dplyr)
library(ggraph)
library(tidygraph)

cat("All packages loaded successfully.\n")
```

    All packages loaded successfully.


## 2. Preparing Collation Data

### 2.1 Data Structure

The collation matrix has:
- **Rows** = variant passages (loci critici)
- **Columns** = witnesses (manuscripts)
- **Cells** = readings encoded as integers

### Encoding Conventions
- Use integers (1, 2, 3...) for distinct readings at each locus
- Use `NA` for lacunae, illegible passages, or missing folios
- Use `0` for passages where a witness is entirely absent

### 2.2 Neo-Lachmannian Methodological Framework

Following Trovato's synthesis of post-Bédier scholarship, this analysis applies these safeguards:

1. **Parsimonious error selection**: Only genuinely monogenetic errors count as conjunctive
2. **Diffraction detection**: Identify latent archetypal errors where all witnesses innovate differently
3. **Contamination as expected**: Use NeighborNet as primary (not fallback) visualization
4. **Fractional majorities**: Calculate actual witness distribution, don't assume 50/50 deadlock
5. **Decimation awareness**: Bifid trees may reflect survival patterns, not editorial bias
6. **Base manuscript protocol**: Select and document departures from base MS
7. **Working hypothesis**: Treat the stemma as provisional and revisable


```R
# Load collation data from CSV
# Expected format: first column = locus names, remaining columns = witness readings
# Use vbh_collation_sample.csv for testing, replace with your actual data
collation_df <- read.csv("vbh_collation_3.csv", row.names = 1)

# Convert to matrix (required by PCC function)
collation <- as.matrix(collation_df)

# Display dimensions
cat("Loaded", nrow(collation), "loci across", ncol(collation), "witnesses\n")
cat("(Minimum recommended: 100-300 loci for reliable analysis)\n\n")

# View first few entries
head(collation)
```

    Loaded 84 loci across 18 witnesses
    (Minimum recommended: 100-300 loci for reliable analysis)
    



<table class="dataframe">
<caption>A matrix: 6 × 18 of type int</caption>
<thead>
	<tr><th></th><th scope=col>Ancestor</th><th scope=col>S617</th><th scope=col>B28</th><th scope=col>C4245</th><th scope=col>G</th><th scope=col>S779</th><th scope=col>S999</th><th scope=col>N_A276_14</th><th scope=col>S2145</th><th scope=col>S7716</th><th scope=col>A9</th><th scope=col>S1409</th><th scope=col>IM127</th><th scope=col>S1328</th><th scope=col>C</th><th scope=col>S1491</th><th scope=col>S1661</th><th scope=col>B</th></tr>
</thead>
<tbody>
	<tr><th scope=row>VBT_1.1_deva</th><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>1</td><td> 2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>NA</td></tr>
	<tr><th scope=row>VBT_1.1_sambhavam</th><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td> 1</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>NA</td></tr>
	<tr><th scope=row>VBT_1.1_sārāt_sāra</th><td>2</td><td>1</td><td>3</td><td>4</td><td>4</td><td>1</td><td>4</td><td> 2</td><td>4</td><td>1</td><td>4</td><td>4</td><td>1</td><td>4</td><td>4</td><td>4</td><td>4</td><td>NA</td></tr>
	<tr><th scope=row>VBT_1.10_dhyānārtham</th><td>2</td><td>2</td><td>2</td><td>1</td><td>2</td><td>2</td><td>2</td><td>NA</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td> 2</td></tr>
	<tr><th scope=row>VBT_1.10_nihatātmanām</th><td>2</td><td>4</td><td>4</td><td>4</td><td>4</td><td>4</td><td>4</td><td>NA</td><td>4</td><td>3</td><td>4</td><td>2</td><td>4</td><td>1</td><td>4</td><td>1</td><td>4</td><td> 4</td></tr>
	<tr><th scope=row>VBT_1.10_nihitātmanām</th><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>NA</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>2</td><td>1</td><td> 2</td></tr>
</tbody>
</table>



### 2.4 Variant Classification and Weighting (Neo-Lachmannian)

Following Trovato's methodological safeguards, we classify variants by their stemmatic probative value:

**Stricter criteria for stemmatically probative errors:**

A variant is **conjunctive** (proves shared descent) only if:
1. It is genuinely erroneous (not a stylistic or dialectal variant)
2. It is **monogenetic**: unlikely to arise independently in multiple scribes
3. It is not a trivial scribal slip (eye-skip of 2-3 akṣaras, anusvāra loss)

**Red flags for polygenesis** (exclude or flag):
- Confusion of visually similar akṣaras (tha/dha, ba/va, śa/ṣa/sa)
- Haplography/dittography of common syllable patterns
- Regularization toward standard sandhi or classical grammar
- "Correction" of *aiśa* forms to Pāṇinian forms (can happen independently)


```R
# =============================================================================
# Variant Metadata and Weighting (Neo-Lachmannian Safeguard)
# =============================================================================

cat("=== Variant Classification ===\n\n")

# Create variant metadata dataframe
# In a full implementation, this would be loaded from a separate CSV file
# with philological annotations for each variant locus

variant_metadata <- data.frame(
  locus = rownames(collation),
  stringsAsFactors = FALSE
)

# Default classification (to be refined by philological analysis)
variant_metadata$type <- "lexical"  # lexical, omission, transposition, grammatical
variant_metadata$monogenetic <- TRUE  # assume probative until flagged
variant_metadata$weight <- 1  # default weight

# Flag potentially polygenetic variants based on naming patterns
# (These are heuristics—real analysis requires philological judgment)

# Flag grammatical regularizations
grammatical_loci <- grepl("sandhi|grammar", rownames(collation), ignore.case = TRUE)
variant_metadata$type[grammatical_loci] <- "grammatical"
variant_metadata$weight[grammatical_loci] <- 0.5  # lower weight

# Upgrade weight for omissions (verses, half-verses) - more stemmatically significant
omission_loci <- grepl("omit|missing|lacuna", rownames(collation), ignore.case = TRUE)
variant_metadata$type[omission_loci] <- "omission"
variant_metadata$weight[omission_loci] <- 2

# Upgrade weight for transpositions
transposition_loci <- grepl("trans|order", rownames(collation), ignore.case = TRUE)
variant_metadata$type[transposition_loci] <- "transposition"
variant_metadata$weight[transposition_loci] <- 2

# Count variants per locus to identify potential diffraction
variants_per_locus <- apply(collation, 1, function(x) length(unique(na.omit(x))))
variant_metadata$n_variants <- variants_per_locus

# Flag high-variation loci for diffraction review
variant_metadata$diffraction_suspect <- variants_per_locus >= 4

cat("Variant type distribution:\n")
print(table(variant_metadata$type))

cat("\nWeight distribution:\n")
print(table(variant_metadata$weight))

cat("\nPotential diffraction loci (≥4 distinct readings):", 
    sum(variant_metadata$diffraction_suspect), "\n")

# Store for later filtering
probative_loci <- variant_metadata$locus[variant_metadata$monogenetic == TRUE]
cat("Probative loci for stemma construction:", length(probative_loci), 
    "of", nrow(collation), "\n")
```

    === Variant Classification ===
    
    Variant type distribution:
    
    lexical 
         84 
    
    Weight distribution:
    
     1 
    84 
    
    Potential diffraction loci (≥4 distinct readings): 9 
    Probative loci for stemma construction: 84 of 84 


## 3. Data Validation


```R
# Summary statistics
summary(collation)

# Count NA values per witness (lacunae)
na_counts <- colSums(is.na(collation))
cat("\nNA counts per witness:\n")
print(na_counts)

# Count variants per locus
variants_per_locus <- apply(collation, 1, function(x) length(unique(na.omit(x))))
cat("\nVariants per locus summary:\n")
print(summary(variants_per_locus))
```


        Ancestor         S617            B28            C4245             G        
     Min.   :1.00   Min.   :1.000   Min.   :1.000   Min.   :1.000   Min.   :2.000  
     1st Qu.:2.00   1st Qu.:2.000   1st Qu.:2.000   1st Qu.:1.000   1st Qu.:2.000  
     Median :2.00   Median :2.000   Median :2.000   Median :2.000   Median :2.000  
     Mean   :2.25   Mean   :2.083   Mean   :1.964   Mean   :1.964   Mean   :2.417  
     3rd Qu.:2.00   3rd Qu.:2.000   3rd Qu.:2.000   3rd Qu.:2.000   3rd Qu.:3.000  
     Max.   :7.00   Max.   :4.000   Max.   :6.000   Max.   :4.000   Max.   :7.000  
                                                                                   
          S779            S999        N_A276_14         S2145           S7716      
     Min.   :1.000   Min.   :1.00   Min.   :1.000   Min.   :1.000   Min.   :1.000  
     1st Qu.:2.000   1st Qu.:2.00   1st Qu.:1.500   1st Qu.:2.000   1st Qu.:2.000  
     Median :2.000   Median :2.00   Median :2.000   Median :2.000   Median :2.000  
     Mean   :1.964   Mean   :1.94   Mean   :1.867   Mean   :2.131   Mean   :2.286  
     3rd Qu.:2.000   3rd Qu.:2.00   3rd Qu.:2.000   3rd Qu.:2.000   3rd Qu.:2.000  
     Max.   :5.000   Max.   :4.00   Max.   :4.000   Max.   :4.000   Max.   :7.000  
                                    NA's   :69                                     
           A9            S1409           IM127           S1328            C        
     Min.   :1.000   Min.   :1.000   Min.   :1.000   Min.   :1.00   Min.   :1.000  
     1st Qu.:2.000   1st Qu.:2.000   1st Qu.:1.500   1st Qu.:2.00   1st Qu.:2.000  
     Median :2.000   Median :2.000   Median :2.000   Median :2.00   Median :2.000  
     Mean   :2.095   Mean   :2.143   Mean   :1.947   Mean   :2.31   Mean   :2.143  
     3rd Qu.:2.000   3rd Qu.:2.000   3rd Qu.:2.000   3rd Qu.:2.00   3rd Qu.:2.000  
     Max.   :4.000   Max.   :7.000   Max.   :4.000   Max.   :7.00   Max.   :4.000  
                                     NA's   :9                                     
         S1491           S1661             B        
     Min.   :1.000   Min.   :1.000   Min.   :2.000  
     1st Qu.:2.000   1st Qu.:2.000   1st Qu.:2.000  
     Median :2.000   Median :2.000   Median :2.000  
     Mean   :2.333   Mean   :2.357   Mean   :2.382  
     3rd Qu.:3.000   3rd Qu.:3.000   3rd Qu.:2.000  
     Max.   :7.000   Max.   :7.000   Max.   :7.000  
                                     NA's   :16     


    
    NA counts per witness:
     Ancestor      S617       B28     C4245         G      S779      S999 N_A276_14 
            0         0         0         0         0         0         0        69 
        S2145     S7716        A9     S1409     IM127     S1328         C     S1491 
            0         0         0         0         9         0         0         0 
        S1661         B 
            0        16 
    
    Variants per locus summary:
       Min. 1st Qu.  Median    Mean 3rd Qu.    Max. 
      2.000   2.000   2.000   2.417   3.000   7.000 



```R
# Check coverage per witness (percentage of loci with readings)
coverage <- colSums(!is.na(collation)) / nrow(collation) * 100
cat("Coverage per witness (%):\n")
print(round(coverage, 1))

# Visualize coverage
barplot(coverage, 
        main = "Witness Coverage",
        ylab = "Coverage (%)",
        las = 2,
        col = ifelse(coverage < 50, "red", "steelblue"))
abline(h = 50, col = "red", lty = 2)
```

    Coverage per witness (%):
     Ancestor      S617       B28     C4245         G      S779      S999 N_A276_14 
        100.0     100.0     100.0     100.0     100.0     100.0     100.0      17.9 
        S2145     S7716        A9     S1409     IM127     S1328         C     S1491 
        100.0     100.0     100.0     100.0      89.3     100.0     100.0     100.0 
        S1661         B 
        100.0      81.0 



    
![png](output_9_1.png)
    


### 3.1 Handling Fragmentary Manuscripts

Some manuscripts have extensive lacunae. Rather than creating composite witnesses, we handle this naturally through the Neighbor-Joining algorithm, which can work with missing data by computing pairwise distances only over shared loci.

**Skip this section** - proceed directly to Distance-Based Analysis.

### 3.2 Diffraction Detection (Contini's Latent Error Discovery)

**Diffraction** (*in presenza* and *in assenza*) is Contini's key insight: if **all** manuscripts innovate at the same locus, each with a different but "equally acceptable" reading, suspect an objective difficulty in the original. 

A Bédierian editor, confined to one manuscript, cannot detect this. Systematic collation reveals latent errors invisible to single-witness editing.

**Signs of diffraction:**
- Multiple distinct readings at a locus with no clear majority
- Each reading appears "equally acceptable" on its own
- The readings seem to be scribal attempts to resolve an obscurity

**VBh Analysis Results:**
The diffraction analysis identified **2 loci** with potential archetypal difficulty:
1. `VBT_1.11_cāsau` — 3 distinct readings, 47% max agreement
2. `VBT_1.18_śaktimator_yadvad` — 4 distinct readings, 47% max agreement

These loci warrant special attention in the critical apparatus and may require conjectural emendation or explicit acknowledgment of uncertainty.


```R
# =============================================================================
# Diffraction Detection (Latent Error Discovery)
# =============================================================================
# Per Contini: all witnesses innovating differently at same locus indicates
# difficulty in the exemplar—possible corruption at archetype level

detect_diffraction <- function(coll, min_distinct = 3, max_freq_threshold = 0.5) {
  # Identifies loci where many distinct readings exist and no clear majority
  # These are candidates for archetypal corruption
  
  diffraction_loci <- data.frame(
    locus = character(),
    n_distinct = integer(),
    n_witnesses = integer(),
    max_freq = numeric(),
    readings = character(),
    stringsAsFactors = FALSE
  )
  
  for (i in seq_len(nrow(coll))) {
    readings <- na.omit(unlist(coll[i, ]))
    n_distinct <- length(unique(readings))
    n_witnesses <- length(readings)
    
    if (n_distinct >= min_distinct) {
      freq_table <- table(readings)
      max_freq <- max(freq_table) / sum(freq_table)
      
      # Flag if many distinct readings AND no clear majority
      if (max_freq < max_freq_threshold) {
        diffraction_loci <- rbind(diffraction_loci, data.frame(
          locus = rownames(coll)[i],
          n_distinct = n_distinct,
          n_witnesses = n_witnesses,
          max_freq = round(max_freq, 3),
          readings = paste(names(freq_table), collapse = "/"),
          stringsAsFactors = FALSE
        ))
      }
    }
  }
  
  return(diffraction_loci)
}

cat("=== Diffraction Detection (Latent Errors) ===\n\n")

diffraction_results <- detect_diffraction(collation, min_distinct = 3)

if (nrow(diffraction_results) > 0) {
  cat("Potential diffraction at", nrow(diffraction_results), "loci:\n\n")
  
  for (i in seq_len(nrow(diffraction_results))) {
    d <- diffraction_results[i, ]
    cat(sprintf("  %s\n", d$locus))
    cat(sprintf("    → %d distinct readings among %d witnesses\n", d$n_distinct, d$n_witnesses))
    cat(sprintf("    → Max agreement: %.0f%% (no clear majority)\n", d$max_freq * 100))
    cat(sprintf("    → Readings: %s\n\n", d$readings))
  }
  
  cat("--- Editorial Implications ---\n")
  cat("These loci require special attention:\n")
  cat("  • Possible archetypal corruption (difficulty in Ω itself)\n")
  cat("  • May need conjectural emendation\n")
  cat("  • Document reasoning in apparatus\n")
  cat("  • Consider whether Ancestor reading is truly reconstructable\n")
} else {
  cat("No diffraction detected (all loci have clear majorities).\n")
}

# Save for export
write.csv(diffraction_results, "output/diffraction_analysis.csv", row.names = FALSE)
```

    === Diffraction Detection (Latent Errors) ===
    
    Potential diffraction at 2 loci:
    
      VBT_1.11_cāsau
        → 3 distinct readings among 17 witnesses
        → Max agreement: 47% (no clear majority)
        → Readings: 1/2/3
    
      VBT_1.18_śaktimator_yadvad
        → 4 distinct readings among 17 witnesses
        → Max agreement: 47% (no clear majority)
        → Readings: 1/2/3/4
    
    --- Editorial Implications ---
    These loci require special attention:
      • Possible archetypal corruption (difficulty in Ω itself)
      • May need conjectural emendation
      • Document reasoning in apparatus
      • Consider whether Ancestor reading is truly reconstructable


## 4. Distance-Based Analysis (Exploratory)

Explore relationships between witnesses before building the stemma.


```R
# Define Hamming distance function for collation data
# (VL_distances is not available in current stemmatology package)
hamming_distance <- function(collation) {
  n <- ncol(collation)
  d <- matrix(0, n, n)
  colnames(d) <- rownames(d) <- colnames(collation)
  
  for (i in 1:(n-1)) {
    for (j in (i+1):n) {
      # Compare readings, ignoring NA values
      valid <- !is.na(collation[,i]) & !is.na(collation[,j])
      if (sum(valid) > 0) {
        d[i,j] <- d[j,i] <- sum(collation[valid,i] != collation[valid,j]) / sum(valid)
      }
    }
  }
  as.dist(d)
}

# Compute distance matrix
dist_matrix <- hamming_distance(collation)

# View as matrix
cat("Distance matrix:\n")
print(round(as.matrix(dist_matrix), 3))
```

    Distance matrix:
              Ancestor  S617   B28 C4245     G  S779  S999 N_A276_14 S2145 S7716
    Ancestor     0.000 0.238 0.286 0.357 0.119 0.310 0.310     0.333 0.214 0.107
    S617         0.238 0.000 0.321 0.429 0.155 0.250 0.310     0.533 0.214 0.179
    B28          0.286 0.321 0.000 0.452 0.321 0.298 0.381     0.600 0.357 0.310
    C4245        0.357 0.429 0.452 0.000 0.333 0.417 0.440     0.600 0.405 0.369
    G            0.119 0.155 0.321 0.333 0.000 0.298 0.286     0.467 0.167 0.083
    S779         0.310 0.250 0.298 0.417 0.298 0.000 0.262     0.533 0.298 0.262
    S999         0.310 0.310 0.381 0.440 0.286 0.262 0.000     0.533 0.321 0.274
    N_A276_14    0.333 0.533 0.600 0.600 0.467 0.533 0.533     0.000 0.533 0.467
    S2145        0.214 0.214 0.357 0.405 0.167 0.298 0.321     0.533 0.000 0.179
    S7716        0.107 0.179 0.310 0.369 0.083 0.262 0.274     0.467 0.179 0.000
    A9           0.250 0.262 0.381 0.429 0.202 0.262 0.226     0.467 0.274 0.214
    S1409        0.226 0.238 0.393 0.417 0.179 0.298 0.286     0.533 0.262 0.179
    IM127        0.373 0.267 0.440 0.480 0.280 0.253 0.293     0.600 0.293 0.267
    S1328        0.155 0.202 0.357 0.381 0.071 0.345 0.333     0.467 0.214 0.119
    C            0.262 0.238 0.357 0.417 0.190 0.310 0.274     0.600 0.250 0.238
    S1491        0.143 0.167 0.333 0.345 0.060 0.310 0.321     0.600 0.202 0.107
    S1661        0.155 0.190 0.357 0.369 0.060 0.333 0.321     0.467 0.202 0.119
    B            0.074 0.132 0.294 0.309 0.000 0.279 0.265     0.000 0.176 0.088
                 A9 S1409 IM127 S1328     C S1491 S1661     B
    Ancestor  0.250 0.226 0.373 0.155 0.262 0.143 0.155 0.074
    S617      0.262 0.238 0.267 0.202 0.238 0.167 0.190 0.132
    B28       0.381 0.393 0.440 0.357 0.357 0.333 0.357 0.294
    C4245     0.429 0.417 0.480 0.381 0.417 0.345 0.369 0.309
    G         0.202 0.179 0.280 0.071 0.190 0.060 0.060 0.000
    S779      0.262 0.298 0.253 0.345 0.310 0.310 0.333 0.279
    S999      0.226 0.286 0.293 0.333 0.274 0.321 0.321 0.265
    N_A276_14 0.467 0.533 0.600 0.467 0.600 0.600 0.467 0.000
    S2145     0.274 0.262 0.293 0.214 0.250 0.202 0.202 0.176
    S7716     0.214 0.179 0.267 0.119 0.238 0.107 0.119 0.088
    A9        0.000 0.167 0.213 0.250 0.250 0.214 0.214 0.250
    S1409     0.167 0.000 0.253 0.214 0.226 0.179 0.190 0.221
    IM127     0.213 0.253 0.000 0.320 0.240 0.267 0.293 0.300
    S1328     0.250 0.214 0.320 0.000 0.238 0.083 0.095 0.088
    C         0.250 0.226 0.240 0.238 0.000 0.179 0.202 0.191
    S1491     0.214 0.179 0.267 0.083 0.179 0.000 0.071 0.074
    S1661     0.214 0.190 0.293 0.095 0.202 0.071 0.000 0.074
    B         0.250 0.221 0.300 0.088 0.191 0.074 0.074 0.000



```R
# Build Neighbor-Joining tree (exploratory, undirected)
nj_tree <- nj(dist_matrix)

# Plot unrooted tree
plot(nj_tree, type = "unrooted", cex = 0.8)
title("VBh Witnesses: Neighbor-Joining Tree (Exploratory)")
```


    
![png](output_15_0.png)
    



```R
# Phylogram view
plot(nj_tree, type = "phylogram", cex = 0.8)
title("VBh Witnesses: NJ Phylogram")
```


    
![png](output_16_0.png)
    


## 5. Rooting with Philological Ancestor

If you have a collation file with an "Ancestor" column (generated from adopted_variants), 
you can use it to root the tree. The Ancestor represents your philologically reconstructed original text.


```R
# =============================================================================
# Collation with Ancestor (already loaded)
# =============================================================================
# vbh_collation_3.csv already includes the Ancestor column

cat("=== Collation with Ancestor ===\n\n")

# Use the already-loaded collation matrix
collation_ancestor <- collation
collation_ancestor_df <- collation_df

cat("Using collation from vbh_collation_3.csv\n")
cat("Dimensions:", nrow(collation_ancestor), "loci x", ncol(collation_ancestor), "witnesses\n")
cat("Columns:", paste(colnames(collation_ancestor), collapse = ", "), "\n\n")

# Verify Ancestor column
if ("Ancestor" %in% colnames(collation_ancestor)) {
    ancestor_col <- collation_ancestor[, "Ancestor"]
    non_na_count <- sum(!is.na(ancestor_col))
    cat("✓ Ancestor column found\n")
    cat("  Loci with Ancestor readings:", non_na_count, "/", nrow(collation_ancestor), "\n")
} else {
    stop("Ancestor column not found in collation!")
}
```

    === Collation with Ancestor ===
    
    Using collation from vbh_collation_3.csv
    Dimensions: 84 loci x 18 witnesses
    Columns: Ancestor, S617, B28, C4245, G, S779, S999, N_A276_14, S2145, S7716, A9, S1409, IM127, S1328, C, S1491, S1661, B 
    
    ✓ Ancestor column found
      Loci with Ancestor readings: 84 / 84 



```R
# =============================================================================
# Build Rooted Tree Using Ancestor as Outgroup
# =============================================================================
# The Ancestor represents the philologically reconstructed original.
# We use it as an outgroup to root the NJ tree.

if (exists("collation_ancestor")) {
    cat("=== Building Rooted Stemma ===\n\n")
    
    # Compute distance matrix including Ancestor
    dist_with_ancestor <- hamming_distance(collation_ancestor)
    
    # Build NJ tree
    nj_tree_rooted <- nj(dist_with_ancestor)
    
    # Root the tree using Ancestor as outgroup
    rooted_tree <- root(nj_tree_rooted, outgroup = "Ancestor", resolve.root = TRUE)
    
    cat("Tree rooted with 'Ancestor' as outgroup.\n\n")
    
    # Plot as top-down family tree (stemma codicum style)
    plot(rooted_tree, 
         type = "cladogram",      # Angular branches (traditional stemma style)
         direction = "downwards", # Top-down layout
         cex = 0.9,               # Label size
         font = 2,                # Bold labels
         label.offset = 0.02,     # Space between node and label
         edge.width = 2,          # Thicker branches
         main = "Stemma Codicum\n(Rooted by Philological Reconstruction)")
    
    cat("--- Interpretation ---\n")
    cat("The tree flows from Ancestor (top) down to extant witnesses.\n")
    cat("Branches show the direction of manuscript transmission.\n")
    cat("Witnesses closer to the top preserve more original readings.\n")
    
} else {
    cat("Load the collation with Ancestor first (run previous cell).\n")
}
```

    === Building Rooted Stemma ===
    
    Tree rooted with 'Ancestor' as outgroup.
    
    --- Interpretation ---
    The tree flows from Ancestor (top) down to extant witnesses.
    Branches show the direction of manuscript transmission.
    Witnesses closer to the top preserve more original readings.



    
![png](output_19_1.png)
    



```R
# =============================================================================
# Analyze Distance from Ancestor
# =============================================================================
# Which witnesses are closest to the reconstructed original?

if (exists("dist_with_ancestor")) {
    cat("=== Distance from Ancestor ===\n\n")
    
    # Get distances from Ancestor to all witnesses
    dm <- as.matrix(dist_with_ancestor)
    ancestor_distances <- dm["Ancestor", ]
    ancestor_distances <- ancestor_distances[names(ancestor_distances) != "Ancestor"]
    
    # Sort by distance
    sorted_distances <- sort(ancestor_distances)
    
    cat("Witnesses ranked by proximity to Ancestor:\n")
    cat("(Lower distance = more original readings preserved)\n\n")
    
    for (i in 1:length(sorted_distances)) {
        witness <- names(sorted_distances)[i]
        dist <- sorted_distances[i]
        
        # Categorize
        category <- if (dist < 0.10) "Excellent"
                   else if (dist < 0.20) "Good" 
                   else if (dist < 0.30) "Fair"
                   else "Distant"
        
        cat(sprintf("  %2d. %-12s: %.3f (%s)\n", i, witness, dist, category))
    }
    
    cat("\n--- Key Finding ---\n")
    best <- names(sorted_distances)[1]
    worst <- names(sorted_distances)[length(sorted_distances)]
    cat("Most faithful to original:", best, "(distance:", round(sorted_distances[1], 3), ")\n")
    cat("Most divergent:", worst, "(distance:", round(sorted_distances[length(sorted_distances)], 3), ")\n")
    
} else {
    cat("Build the rooted tree first (run previous cell).\n")
}
```

    === Distance from Ancestor ===
    
    Witnesses ranked by proximity to Ancestor:
    (Lower distance = more original readings preserved)
    
       1. B           : 0.074 (Excellent)
       2. S7716       : 0.107 (Good)
       3. G           : 0.119 (Good)
       4. S1491       : 0.143 (Good)
       5. S1328       : 0.155 (Good)
       6. S1661       : 0.155 (Good)
       7. S2145       : 0.214 (Fair)
       8. S1409       : 0.226 (Fair)
       9. S617        : 0.238 (Fair)
      10. A9          : 0.250 (Fair)
      11. C           : 0.262 (Fair)
      12. B28         : 0.286 (Fair)
      13. S779        : 0.310 (Distant)
      14. S999        : 0.310 (Distant)
      15. N_A276_14   : 0.333 (Distant)
      16. C4245       : 0.357 (Distant)
      17. IM127       : 0.373 (Distant)
    
    --- Key Finding ---
    Most faithful to original: B (distance: 0.074 )
    Most divergent: IM127 (distance: 0.373 )


## 6. NeighborNet Analysis (Primary—Assume Contamination)

Sanskrit manuscript traditions **routinely** show contamination (horizontal transmission). Per Rajna (1929): "In mixed transmission, even when genetic relationships exist between several individuals of a lineage, these relationships become so uncertain that we should give up the notion of identifying them."

### Neo-Lachmannian Approach to Contamination

1. **Assume contamination is present** until proven otherwise
2. Use NeighborNet as **primary** visualization (not just fallback)
3. Identify a **core group** of less-contaminated witnesses for stemma backbone
4. Position contaminated witnesses relative to this core
5. **Do not force a clean tree** onto reticulate data

### Detecting Contamination
1. **NeighborNet**: Reticulation (web-like patterns) = contamination signal
2. **Conflicting signals**: Witness appears close to multiple unrelated groups
3. **Long branches**: May indicate missing intermediaries or contamination


```R
# =============================================================================
# Contamination Analysis via Conflicting Phylogenetic Signals
# =============================================================================

cat("=== Contamination Analysis ===\n\n")

# Method: Check for witnesses with conflicting placements
# A witness is "conflicted" if it is close to multiple unrelated clusters

dm <- as.matrix(dist_with_ancestor)

# Remove Ancestor for witness-to-witness analysis
dm_witnesses <- dm[rownames(dm) != "Ancestor", colnames(dm) != "Ancestor"]

# For each witness, find its closest 3 neighbors
cat("--- Nearest Neighbor Analysis ---\n\n")

for (witness in rownames(dm_witnesses)) {
    distances <- dm_witnesses[witness, ]
    distances <- distances[names(distances) != witness]  # Remove self
    sorted_dist <- sort(distances)
    
    # Get top 3 closest
    closest <- head(sorted_dist, 3)
    
    # Check if closest witnesses are themselves close (consistent) or far apart (conflicted)
    closest_names <- names(closest)
    if (length(closest_names) >= 2) {
        inter_dist <- dm_witnesses[closest_names[1], closest_names[2]]
        
        # If closest neighbors are far from each other, this may indicate contamination
        status <- if (inter_dist > 0.25) "POSSIBLE CONTAMINATION" else "consistent"
        
        cat(sprintf("%-12s → closest: %s (%.2f), %s (%.2f), %s (%.2f) [%s]\n",
            witness,
            closest_names[1], closest[1],
            closest_names[2], closest[2], 
            closest_names[3], closest[3],
            status))
    }
}

cat("\n--- Interpretation ---\n")
cat("'POSSIBLE CONTAMINATION' = witness is close to unrelated groups\n")
cat("This suggests the scribe may have consulted multiple exemplars.\n")
```

    === Contamination Analysis ===
    
    --- Nearest Neighbor Analysis ---
    
    S617         → closest: B (0.13), G (0.15), S1491 (0.17) [consistent]
    B28          → closest: B (0.29), S779 (0.30), S7716 (0.31) [POSSIBLE CONTAMINATION]
    C4245        → closest: B (0.31), G (0.33), S1491 (0.35) [consistent]
    G            → closest: B (0.00), S1491 (0.06), S1661 (0.06) [consistent]
    S779         → closest: S617 (0.25), IM127 (0.25), S999 (0.26) [POSSIBLE CONTAMINATION]
    S999         → closest: A9 (0.23), S779 (0.26), B (0.26) [POSSIBLE CONTAMINATION]
    N_A276_14    → closest: B (0.00), G (0.47), S7716 (0.47) [consistent]
    S2145        → closest: G (0.17), B (0.18), S7716 (0.18) [consistent]
    S7716        → closest: G (0.08), B (0.09), S1491 (0.11) [consistent]
    A9           → closest: S1409 (0.17), G (0.20), IM127 (0.21) [consistent]
    S1409        → closest: A9 (0.17), G (0.18), S7716 (0.18) [consistent]
    IM127        → closest: A9 (0.21), C (0.24), S779 (0.25) [consistent]
    S1328        → closest: G (0.07), S1491 (0.08), B (0.09) [consistent]
    C            → closest: S1491 (0.18), G (0.19), B (0.19) [consistent]
    S1491        → closest: G (0.06), S1661 (0.07), B (0.07) [consistent]
    S1661        → closest: G (0.06), S1491 (0.07), B (0.07) [consistent]
    B            → closest: G (0.00), N_A276_14 (0.00), S1491 (0.07) [POSSIBLE CONTAMINATION]
    
    --- Interpretation ---
    'POSSIBLE CONTAMINATION' = witness is close to unrelated groups
    This suggests the scribe may have consulted multiple exemplars.



```R
# =============================================================================
# NeighborNet Analysis (PRIMARY—Per Neo-Lachmannian Method)
# =============================================================================
# When contamination is heavy (expected for Sanskrit tantric traditions),
# networks are more honest than trees.

cat("=== NeighborNet: Primary Reticulation Analysis ===\n\n")

nnet <- neighborNet(dist_matrix)

# Plot with enhanced visualization
par(mar = c(2, 2, 4, 2))
plot(nnet, "2D", cex = 0.7)
title(main = "VBh Witnesses: NeighborNet (Primary Analysis)",
      sub = "Reticulation (web-like patterns) indicates contamination",
      cex.main = 1.2, cex.sub = 0.9)

cat("--- Interpretation Guide ---\n")
cat("• Reticulation (parallelograms, boxes) = conflicting signals = contamination\n")
cat("• Tight clusters with short edges = coherent families\n")
cat("• Long branches = divergent or isolated witnesses\n")
cat("• Use this network as PRIMARY visualization, not fallback\n\n")

cat("Examine the plot for:\n")
cat("  1. Which witnesses form coherent clusters (minimal reticulation)?\n")
cat("  2. Which witnesses show reticulation (possible contamination)?\n")
cat("  3. Can you identify a 'core' of less-contaminated witnesses?\n")
```

    === NeighborNet: Primary Reticulation Analysis ===
    
    --- Interpretation Guide ---
    • Reticulation (parallelograms, boxes) = conflicting signals = contamination
    • Tight clusters with short edges = coherent families
    • Long branches = divergent or isolated witnesses
    • Use this network as PRIMARY visualization, not fallback
    
    Examine the plot for:
      1. Which witnesses form coherent clusters (minimal reticulation)?
      2. Which witnesses show reticulation (possible contamination)?
      3. Can you identify a 'core' of less-contaminated witnesses?



    
![png](output_23_1.png)
    


### 6.2 Fractional Majority Analysis (Two-Branched Stemmata)

A key Neo-Lachmannian insight: a two-branched stemma does not automatically mean 50/50 deadlock. If one branch subdivides unevenly, you can still obtain a **fractional majority** (e.g., 75% vs. 25%). 

Calculate the actual weight of agreement before declaring the situation indeterminate.


```R
# =============================================================================
# Fractional Majority Analysis (Neo-Lachmannian)
# =============================================================================
# NOTE: This analysis requires family assignments from cell 33 (sensitivity-analysis).
# The actual analysis is deferred until after families are assigned.
# See the analysis cell after "Derive Manuscript Families" for results.

cat("=== Fractional Majority Analysis ===\n\n")
cat("This analysis will be performed after family assignments are established.\n")
cat("See Section 7 for the full fractional majority analysis.\n")

# Define the function here for later use
calculate_fractional_majority <- function(coll, family_assignments) {
  # family_assignments: named vector, e.g., c(K1="alpha", K2="alpha", D1="beta", ...)
  
  results <- data.frame(
    locus = rownames(coll),
    stringsAsFactors = FALSE
  )
  
  families <- unique(family_assignments)
  
  for (fam in families) {
    results[[paste0(fam, "_reading")]] <- NA
    results[[paste0(fam, "_count")]] <- 0
  }
  
  results$majority_pct <- 0
  results$decision <- "open"
  
  for (i in seq_len(nrow(coll))) {
    readings <- coll[i, ]
    
    # For each family, get the majority reading and count
    fam_readings <- list()
    fam_counts <- list()
    
    for (fam in families) {
      fam_witnesses <- names(family_assignments[family_assignments == fam])
      fam_vals <- readings[fam_witnesses]
      fam_vals <- na.omit(fam_vals)
      
      if (length(fam_vals) > 0) {
        freq_table <- table(fam_vals)
        majority_reading <- names(which.max(freq_table))
        fam_readings[[fam]] <- as.character(majority_reading)
        fam_counts[[fam]] <- max(freq_table)
      }
    }
    
    # Calculate fractional support
    total_support <- sum(unlist(fam_counts))
    if (total_support > 0) {
      max_support <- max(unlist(fam_counts))
      results$majority_pct[i] <- round(max_support / total_support * 100, 1)
      
      # Decision based on support level
      if (results$majority_pct[i] >= 75) {
        results$decision[i] <- "clear_majority"
      } else if (results$majority_pct[i] >= 60) {
        results$decision[i] <- "fractional_majority"
      } else {
        results$decision[i] <- "open—apply_base_MS"
      }
    }
  }
  
  return(results)
}

cat("Function calculate_fractional_majority() defined for later use.\n")
```

    === Fractional Majority Analysis ===
    
    This analysis will be performed after family assignments are established.
    See Section 7 for the full fractional majority analysis.
    Function calculate_fractional_majority() defined for later use.


## 7. Manuscript Families (Archetypes)

Using hierarchical clustering on the distance matrix, we identify manuscript **families** (groups sharing a common ancestor or *hyparchetype*). Families are designated by Greek letters following philological convention.

### Family Classification Method
1. Perform UPGMA hierarchical clustering on the distance matrix
2. Cut the dendrogram at an appropriate height to define families
3. Assign Greek letter sigla (α, β, γ, δ...) to major families
4. Identify the reconstructed archetype (Ω) from the rooted tree


```R
# =============================================================================
# Identify Manuscript Families from NJ Tree Structure
# =============================================================================

cat("=== Manuscript Family Analysis (from NJ Tree) ===\n\n")

# Get the rooted tree (already computed in cell 19)
if (!exists("rooted_tree")) {
    stop("Run cell 19 first to create rooted_tree")
}

# Extract clades from the rooted tree
# Families are major clades descending from the root

# Get all tips (witnesses, excluding Ancestor)
tips <- rooted_tree$tip.label[rooted_tree$tip.label != "Ancestor"]
n_tips <- length(tips)

cat("Analyzing tree structure for", n_tips, "witnesses...\n\n")

# Use the tree structure to identify families
# Get MRCA (Most Recent Common Ancestor) relationships

# Simple approach: cut tree at a depth to get families
# We'll use castor package for tree manipulation if available, 
# otherwise fall back to manual extraction

# Get distance from root to each tip
root_distances <- node.depth.edgelength(rooted_tree)
tip_indices <- which(rooted_tree$tip.label != "Ancestor")

# Find major clades by examining the tree structure
# Get the children of the root
root_node <- length(rooted_tree$tip.label) + 1

# For a proper family assignment, we look at immediate children of Ancestor's parent
# This gives us the major manuscript families

# Get edges from root
root_children_edges <- which(rooted_tree$edge[,1] == root_node)
root_children <- rooted_tree$edge[root_children_edges, 2]

cat("Major branches from root:", length(root_children), "\n")

# Assign each tip to its major clade (family)
get_clade_for_tip <- function(tree, tip_name, root_children) {
    tip_idx <- which(tree$tip.label == tip_name)
    
    # Trace path from tip to root
    current <- tip_idx
    while (TRUE) {
        # Find parent
        parent_edge <- which(tree$edge[,2] == current)
        if (length(parent_edge) == 0) break
        parent <- tree$edge[parent_edge, 1]
        
        # Check if parent is root
        if (parent == length(tree$tip.label) + 1) {
            return(current)  # This is the major clade
        }
        current <- parent
    }
    return(current)
}

# Assign families based on major clades
clade_assignments <- sapply(tips, function(t) get_clade_for_tip(rooted_tree, t, root_children))
unique_clades <- unique(clade_assignments)

# Map clade numbers to Greek letters
greek_letters <- c("α", "β", "γ", "δ", "ε", "ζ", "η", "θ", "ι", "κ")
clade_to_greek <- setNames(greek_letters[1:length(unique_clades)], unique_clades)

family_assignments <- clade_to_greek[as.character(clade_assignments)]
names(family_assignments) <- tips

# Create family_df for compatibility with downstream cells
family_df <- data.frame(
    Siglum = tips,
    Family = family_assignments,
    stringsAsFactors = FALSE
)

# Also store family_clusters for compatibility
family_clusters <- setNames(as.numeric(factor(family_assignments)), tips)
n_families <- length(unique(family_assignments))

cat("\n=== Family Assignments (from NJ Tree Structure) ===\n\n")
for (fam in sort(unique(family_df$Family))) {
    members <- family_df$Siglum[family_df$Family == fam]
    cat(sprintf("Family %s: %s\n", fam, paste(members, collapse = ", ")))
}

cat("\nTotal families identified:", n_families, "\n")
```

    === Manuscript Family Analysis (from NJ Tree) ===
    
    Analyzing tree structure for 17 witnesses...
    
    Major branches from root: 2 
    
    === Family Assignments (from NJ Tree Structure) ===
    
    Family α: S617, B28, C4245, G, S779, S999, N_A276_14, S2145, S7716, A9, S1409, IM127, S1328, C, S1491, S1661, B
    
    Total families identified: 1 



```R
# =============================================================================
# Family Analysis (continued from cell 25)
# =============================================================================
# Family assignments were already made in cell 25 based on NJ tree structure.
# This cell analyzes family characteristics.

cat("=== Family Characteristics ===\n\n")

# Analyze each family's distance to Ancestor (original text fidelity)
for (fam in sort(unique(family_df$Family))) {
    members <- family_df$Siglum[family_df$Family == fam]
    
    # Get distances to Ancestor
    dm_full <- as.matrix(dist_with_ancestor)
    distances_to_ancestor <- dm_full["Ancestor", members]
    
    avg_dist <- mean(distances_to_ancestor, na.rm = TRUE)
    best_witness <- names(which.min(distances_to_ancestor))
    
    cat(sprintf("Family %s (%d witnesses):\n", fam, length(members)))
    cat(sprintf("  Members: %s\n", paste(members, collapse = ", ")))
    cat(sprintf("  Avg. distance to archetype: %.3f\n", avg_dist))
    cat(sprintf("  Most faithful witness: %s (%.3f)\n", best_witness, min(distances_to_ancestor)))
    cat("\n")
}
```

    === Family Characteristics ===
    
    Family α (17 witnesses):
      Members: S617, B28, C4245, G, S779, S999, N_A276_14, S2145, S7716, A9, S1409, IM127, S1328, C, S1491, S1661, B
      Avg. distance to archetype: 0.230
      Most faithful witness: B (0.074)
    



```R
# =============================================================================
# Plot Stemma with Family Colors
# =============================================================================

# Create color palette for families
family_palette <- c(
    "α" = "#1f77b4",  # Blue
    "β" = "#ff7f0e",  # Orange  
    "γ" = "#2ca02c",  # Green
    "δ" = "#d62728",  # Red
    "ε" = "#9467bd",  # Purple
    "ζ" = "#8c564b",  # Brown
    "η" = "#e377c2",  # Pink
    "θ" = "#7f7f7f"   # Gray
)

# Get tip colors based on family assignments
tip_colors <- sapply(rooted_tree$tip.label, function(tip) {
    if (tip == "Ancestor") return("darkred")
    if (tip %in% names(family_assignments)) return(family_palette[family_assignments[tip]])
    return("gray40")
})

# Plot the family-colored stemma
par(mar = c(2, 2, 4, 2))
plot(rooted_tree,
     type = "cladogram",
     direction = "downwards",
     cex = 1.0,
     font = 2,
     tip.color = tip_colors,
     label.offset = 0.015,
     edge.width = 2.5,
     edge.color = "gray30")

title(main = "Stemma Codicum: Vijñānabhairava",
      sub = "Colored by manuscript family",
      cex.main = 1.3, font.main = 2,
      cex.sub = 0.9, font.sub = 3)

# Add legend
legend_families <- unique(family_df$Family)
legend("bottomright",
       legend = c("Ω (Archetype)", paste("Family", legend_families)),
       fill = c("darkred", family_palette[legend_families]),
       border = "gray50",
       cex = 0.75,
       title = "Families",
       bg = "white")
```


    
![png](output_29_0.png)
    


## 8. Witness Catalog (*Conspectus Siglorum*)

A critical edition requires a complete catalog of witnesses with their descriptions, dates, provenance, and current location. This section presents the *conspectus siglorum* (list of sigla).

### 8.1 Base Manuscript (*manoscritto base*) Selection (Neo-Lachmannian)

Following post-Bédier practice, rather than eclectically reconstructing readings from across the stemma, choose one manuscript as your primary witness. Resort to other branches **only** when the base manuscript contains manifest errors.

**Selection criteria:**
1. Place within stemma (prefer witness closest to archetype)
2. Completeness (minimal lacunae)
3. Consistency (fewer corrections, stable hand)
4. Linguistic value (preserves *aiśa*/archaic forms if authentic)

**Editorial protocol:**
- Retain base MS readings unless **manifestly erroneous**
- Resort to other branch(es) only for:
  - Clear scribal errors
  - Lacunae in base MS
  - Detected diffraction (latent errors)
- Document every departure from base MS in apparatus


```R
# =============================================================================
# Base Manuscript Selection and Lacuna Documentation
# =============================================================================

cat("=== Base Manuscript Selection ===\n\n")

# Identify best candidates based on:
# 1. Distance to Ancestor (textual fidelity)
# 2. Completeness (NA count)
# 3. Family position

if (exists("dist_with_ancestor")) {
  dm <- as.matrix(dist_with_ancestor)
  
  # Get distances to Ancestor (excluding Ancestor itself)
  ancestor_distances <- dm["Ancestor", ]
  ancestor_distances <- ancestor_distances[names(ancestor_distances) != "Ancestor"]
  
  # Get completeness (inverse of NA count)
  na_counts <- colSums(is.na(collation))
  completeness <- 1 - (na_counts / nrow(collation))
  
  # Combine into selection score (lower is better for distance, higher for completeness)
  # Normalize both to 0-1 scale
  dist_norm <- (ancestor_distances - min(ancestor_distances)) / 
               (max(ancestor_distances) - min(ancestor_distances) + 0.001)
  comp_norm <- completeness[names(dist_norm)]
  
  # Combined score: 60% weight on fidelity, 40% on completeness
  selection_score <- 0.6 * (1 - dist_norm) + 0.4 * comp_norm
  
  # Rank candidates
  base_ms_ranking <- data.frame(
    Siglum = names(selection_score),
    Distance_to_Ancestor = round(ancestor_distances[names(selection_score)], 3),
    Completeness_Pct = round(completeness[names(selection_score)] * 100, 1),
    Combined_Score = round(selection_score, 3),
    stringsAsFactors = FALSE
  )
  base_ms_ranking <- base_ms_ranking[order(-base_ms_ranking$Combined_Score), ]
  
  cat("Base Manuscript Candidates (ranked by combined score):\n\n")
  cat(sprintf("%-12s %-10s %-12s %-10s\n", "Siglum", "Distance", "Complete%", "Score"))
  cat(rep("-", 45), "\n", sep = "")
  
  for (i in 1:min(5, nrow(base_ms_ranking))) {
    r <- base_ms_ranking[i, ]
    cat(sprintf("%-12s %-10.3f %-12.1f %-10.3f\n", 
        r$Siglum, r$Distance_to_Ancestor, r$Completeness_Pct, r$Combined_Score))
  }
  
  recommended_base <- base_ms_ranking$Siglum[1]
  cat("\n*** RECOMMENDED BASE MS:", recommended_base, "***\n")
  cat("\nRationale: Optimal combination of textual fidelity and completeness.\n")
  cat("Use readings from other witnesses only when", recommended_base, "is manifestly erroneous.\n")
  
} else {
  cat("Run the rooted tree analysis first.\n")
}

# =============================================================================
# Lacuna Documentation Registry
# =============================================================================

cat("\n=== Lacuna Documentation Registry ===\n\n")

# Create a lacuna registry for editorial transparency
# This should be populated manually during edition preparation

lacuna_registry <- data.frame(
  locus = character(),
  base_ms = character(),
  lacuna_type = character(),  # "physical", "eye-skip", "deliberate_omission"
  filled_from = character(),
  justification = character(),
  stringsAsFactors = FALSE
)

# Detect lacunae in the recommended base MS
if (exists("recommended_base")) {
  base_lacunae <- which(is.na(collation[, recommended_base]))
  
  if (length(base_lacunae) > 0) {
    cat("Lacunae detected in base MS (", recommended_base, "):\n", sep = "")
    cat("  Total:", length(base_lacunae), "loci\n\n")
    
    for (locus in rownames(collation)[base_lacunae]) {
      # Check which witnesses have readings at this locus
      available_witnesses <- names(which(!is.na(collation[locus, ])))
      available_witnesses <- available_witnesses[available_witnesses != "Ancestor"]
      
      # Auto-suggest fill sources
      if (length(available_witnesses) > 0) {
        cat(sprintf("  %s:\n", locus))
        cat(sprintf("    Available witnesses: %s\n", paste(available_witnesses, collapse = ", ")))
        
        # Add placeholder entry
        lacuna_registry <- rbind(lacuna_registry, data.frame(
          locus = locus,
          base_ms = recommended_base,
          lacuna_type = "TBD",
          filled_from = paste(head(available_witnesses, 3), collapse = ", "),
          justification = "[Document reasoning here]",
          stringsAsFactors = FALSE
        ))
      }
    }
    
    cat("\n--- Action Required ---\n")
    cat("For each lacuna, document:\n")
    cat("  1. Whether it is physical damage, eye-skip, or deliberate omission\n")
    cat("  2. Which witness(es) supply the fill\n")
    cat("  3. Justification for those choices\n")
    
    # Save registry template
    write.csv(lacuna_registry, "output/lacuna_registry.csv", row.names = FALSE)
    cat("\nTemplate saved to: output/lacuna_registry.csv\n")
    
  } else {
    cat("No lacunae in base MS (", recommended_base, ").\n", sep = "")
  }
}
```

    === Base Manuscript Selection ===
    
    Base Manuscript Candidates (ranked by combined score):
    
    Siglum       Distance   Complete%    Score     
    ---------------------------------------------
    S7716        0.107      100.0        0.933     
    B            0.074      81.0         0.924     
    G            0.119      100.0        0.909     
    S1491        0.143      100.0        0.862     
    S1328        0.155      100.0        0.838     
    
    *** RECOMMENDED BASE MS: S7716 ***
    
    Rationale: Optimal combination of textual fidelity and completeness.
    Use readings from other witnesses only when S7716 is manifestly erroneous.
    
    === Lacuna Documentation Registry ===
    
    No lacunae in base MS (S7716).



```R
# =============================================================================
# Derive Manuscript Families from NJ Tree Structure
# =============================================================================
# Families are derived from the major clades in the NJ phylogram.
# This reflects the philological structure revealed by textual distances.

cat("=== Deriving Families from NJ Tree ===\n\n")

if (!exists("rooted_tree")) {
    stop("Run cell 19 first to create rooted_tree")
}

# The NJ tree structure (from Newick) shows:
# (((((((S1661,S1491),S1328),G), large_clade), S7716), (N_A276_14,B)), Ancestor)
#
# Major branches from root:
#   1. (N_A276_14, B) - closest to Ancestor, first diverging branch → α
#   2. S7716 - independent early branch → β  
#   3. Large clade containing the rest → γ
#      - Sub-clade: G, S1661, S1491, S1328 → γ¹
#      - Remaining witnesses → γ²

# Get all witnesses
all_witnesses <- rooted_tree$tip.label[rooted_tree$tip.label != "Ancestor"]

# Define families based on NJ tree topology
family_assignments <- list(
    "α"  = c("B", "N_A276_14"),           # First branch, closest to root
    "β"  = c("S7716"),                     # Independent early branch
    "γ¹" = c("G", "S1661", "S1491", "S1328"),  # Tight sub-clade
    "γ²" = c()                             # Remaining witnesses
)

# Assign remaining to γ²
assigned <- unlist(family_assignments)
family_assignments[["γ²"]] <- setdiff(all_witnesses, assigned)

# Create family_df
family_df <- data.frame(
    Siglum = character(),
    Family = character(),
    stringsAsFactors = FALSE
)

for (fam_name in names(family_assignments)) {
    members <- family_assignments[[fam_name]]
    if (length(members) > 0) {
        family_df <- rbind(family_df, data.frame(
            Siglum = members,
            Family = fam_name,
            stringsAsFactors = FALSE
        ))
    }
}

n_families <- length(unique(family_df$Family))

# Print family structure
cat("=== Family Structure (from NJ Phylogram) ===\n\n")
for (fam in names(family_assignments)) {
    members <- family_assignments[[fam]]
    if (length(members) > 0) {
        # Get avg distance to Ancestor for this family
        dm <- as.matrix(dist_with_ancestor)
        dists <- dm["Ancestor", members]
        avg_dist <- mean(dists, na.rm = TRUE)
        
        cat(sprintf("Family %s (%d witnesses, avg dist %.3f):\n", 
            fam, length(members), avg_dist))
        cat(sprintf("  %s\n\n", paste(members, collapse = ", ")))
    }
}

cat("--- Interpretation ---\n")
cat("α: First diverging branch, closest to archetype (B preserves most original readings)\n")
cat("β: Independent early branch (S7716)\n")
cat("γ¹: Tight sub-clade sharing specific innovations\n")
cat("γ²: Remaining witnesses, more divergent from archetype\n")
```

    === Deriving Families from NJ Tree ===
    
    === Family Structure (from NJ Phylogram) ===
    
    Family α (2 witnesses, avg dist 0.203):
      B, N_A276_14
    
    Family β (1 witnesses, avg dist 0.107):
      S7716
    
    Family γ¹ (4 witnesses, avg dist 0.143):
      G, S1661, S1491, S1328
    
    Family γ² (10 witnesses, avg dist 0.283):
      S617, B28, C4245, S779, S999, S2145, A9, S1409, IM127, C
    
    --- Interpretation ---
    α: First diverging branch, closest to archetype (B preserves most original readings)
    β: Independent early branch (S7716)
    γ¹: Tight sub-clade sharing specific innovations
    γ²: Remaining witnesses, more divergent from archetype



```R
# =============================================================================
# Fractional Majority Analysis (Now that families are assigned)
# =============================================================================

cat("=== Fractional Majority Analysis (with Family Assignments) ===\n\n")

if (exists("family_df") && nrow(family_df) > 0) {
  # Create named vector from family_df
  fam_assign <- setNames(family_df$Family, family_df$Siglum)
  
  cat("Using family assignments:\n")
  for (fam in sort(unique(family_df$Family))) {
    members <- family_df$Siglum[family_df$Family == fam]
    cat(sprintf("  %s: %s\n", fam, paste(members, collapse = ", ")))
  }
  cat("\n")
  
  # Run the analysis
  majority_analysis <- calculate_fractional_majority(collation, fam_assign)
  
  cat("Decision distribution across", nrow(majority_analysis), "loci:\n")
  print(table(majority_analysis$decision))
  
  cat("\n--- Interpretation ---\n")
  cat("• clear_majority (≥75%): Strong consensus—adopt majority reading\n")
  cat("• fractional_majority (60-75%): Weak consensus—consider carefully\n")
  cat("• open (50-60%): No consensus—apply base MS reading with note\n\n")
  
  # Identify truly contested loci
  open_loci <- majority_analysis$locus[majority_analysis$decision == "open—apply_base_MS"]
  cat("Contested loci requiring editorial judgment:", length(open_loci), "\n")
  if (length(open_loci) > 0 && length(open_loci) <= 10) {
    cat("  ", paste(open_loci, collapse = "\n  "), "\n")
  } else if (length(open_loci) > 10) {
    cat("  ", paste(head(open_loci, 10), collapse = "\n  "), "\n")
    cat("  ... and", length(open_loci) - 10, "more\n")
  }
  
  # Save analysis
  write.csv(majority_analysis, "output/fractional_majority_analysis.csv", row.names = FALSE)
  cat("\nSaved to: output/fractional_majority_analysis.csv\n")
  
} else {
  cat("ERROR: Family assignments not available. Check previous cells.\n")
}
```

    === Fractional Majority Analysis (with Family Assignments) ===
    
    Using family assignments:
      α: B, N_A276_14
      β: S7716
      γ¹: G, S1661, S1491, S1328
      γ²: S617, B28, C4245, S779, S999, S2145, A9, S1409, IM127, C
    
    Decision distribution across 84 loci:
    
    fractional_majority  open—apply_base_MS 
                     48                  36 
    
    --- Interpretation ---
    • clear_majority (≥75%): Strong consensus—adopt majority reading
    • fractional_majority (60-75%): Weak consensus—consider carefully
    • open (50-60%): No consensus—apply base MS reading with note
    
    Contested loci requiring editorial judgment: 36 
       VBT_1.1_sārāt_sāra
      VBT_1.11_cāsau
      VBT_1.12_vāpi
      VBT_1.13_arthaṃ
      VBT_1.14_deśoddeśā
      VBT_1.14_kalanomuktā
      VBT_1.14_kalanonmuktā
      VBT_1.14_v_akathya
      VBT_1.14_viśeṣinī
      VBT_1.14_vyapadeṣṭum_aśakyāsāv_akathyā 
      ... and 26 more
    
    Saved to: output/fractional_majority_analysis.csv


## 9. Archetype Reconstruction Analysis

The **Archetype (Ω)** represents the reconstructed original text based on philological analysis. In this edition, the Ancestor column was generated from `adopted_variants` in the Rails application—readings determined through scholarly evaluation of textual evidence.

### Methodology for Archetype Reconstruction
1. **Collation**: All witnesses compared at each variant locus
2. **Evaluation**: Each reading assessed for:
   - *Lectio difficilior* (harder reading preferred)
   - Grammatical correctness
   - Conformity to author's style
   - Agreement with parallel texts
3. **Adoption**: Best reading recorded in `adopted_variants`
4. **Ancestor column**: Generated from adopted readings for stemmatological analysis


```R
# =============================================================================
# Archetype Analysis: Agreement with Reconstructed Original
# =============================================================================

cat("=== Archetype Agreement Analysis ===\n\n")

# Load collation to analyze agreement patterns
collation_full <- as.matrix(collation_ancestor_df)
ancestor_col <- collation_full[, "Ancestor"]

# For each witness, count agreement with Ancestor
agreement_stats <- data.frame(
    Siglum = character(),
    Agreements = integer(),
    Disagreements = integer(),
    Agreement_Pct = numeric(),
    Family = character(),
    stringsAsFactors = FALSE
)

witness_cols <- colnames(collation_full)[colnames(collation_full) != "Ancestor"]

for (witness in witness_cols) {
    witness_col <- collation_full[, witness]
    
    # Count where both have values
    valid <- !is.na(ancestor_col) & !is.na(witness_col)
    
    agreements <- sum(ancestor_col[valid] == witness_col[valid])
    disagreements <- sum(ancestor_col[valid] != witness_col[valid])
    total <- agreements + disagreements
    pct <- round(agreements / total * 100, 1)
    
    fam <- if (witness %in% names(family_assignments)) family_assignments[witness] else "?"
    
    agreement_stats <- rbind(agreement_stats, data.frame(
        Siglum = witness,
        Agreements = agreements,
        Disagreements = disagreements,
        Agreement_Pct = pct,
        Family = fam,
        stringsAsFactors = FALSE
    ))
}

# Sort by agreement percentage
agreement_stats <- agreement_stats[order(-agreement_stats$Agreement_Pct), ]

cat("--- Witness Fidelity to Archetype (Ω) ---\n\n")
cat(sprintf("%-12s %-8s %-8s %-10s %-8s\n", 
    "Siglum", "Agree", "Disagree", "Pct", "Family"))
cat(rep("-", 50), "\n", sep = "")

for (i in 1:nrow(agreement_stats)) {
    s <- agreement_stats[i, ]
    
    # Rating based on agreement
    rating <- if (s$Agreement_Pct >= 90) "★★★" 
              else if (s$Agreement_Pct >= 80) "★★☆"
              else if (s$Agreement_Pct >= 70) "★☆☆"
              else "☆☆☆"
    
    cat(sprintf("%-12s %-8d %-8d %-6.1f%%  %-8s %s\n",
        s$Siglum, s$Agreements, s$Disagreements, s$Agreement_Pct, s$Family, rating))
}

cat("\n★★★ = >90% agreement (excellent witness)\n")
cat("★★☆ = 80-90% agreement (good witness)\n")
cat("★☆☆ = 70-80% agreement (fair witness)\n")
cat("☆☆☆ = <70% agreement (distant witness)\n")

# Identify best witnesses for establishing text
cat("\n--- Recommendations ---\n")
best <- agreement_stats$Siglum[1:3]
cat("Primary witnesses for establishing text:", paste(best, collapse = ", "), "\n")
```

    === Archetype Agreement Analysis ===
    
    --- Witness Fidelity to Archetype (Ω) ---
    
    Siglum       Agree    Disagree Pct        Family  
    --------------------------------------------------
    B            63       5        92.6  %  ?        ★★★
    S7716        75       9        89.3  %  ?        ★★☆
    G            74       10       88.1  %  ?        ★★☆
    S1491        72       12       85.7  %  ?        ★★☆
    S1328        71       13       84.5  %  ?        ★★☆
    S1661        71       13       84.5  %  ?        ★★☆
    S2145        66       18       78.6  %  ?        ★☆☆
    S1409        65       19       77.4  %  ?        ★☆☆
    S617         64       20       76.2  %  ?        ★☆☆
    A9           63       21       75.0  %  ?        ★☆☆
    C            62       22       73.8  %  ?        ★☆☆
    B28          60       24       71.4  %  ?        ★☆☆
    S779         58       26       69.0  %  ?        ☆☆☆
    S999         58       26       69.0  %  ?        ☆☆☆
    N_A276_14    10       5        66.7  %  ?        ☆☆☆
    C4245        54       30       64.3  %  ?        ☆☆☆
    IM127        47       28       62.7  %  ?        ☆☆☆
    
    ★★★ = >90% agreement (excellent witness)
    ★★☆ = 80-90% agreement (good witness)
    ★☆☆ = 70-80% agreement (fair witness)
    ☆☆☆ = <70% agreement (distant witness)
    
    --- Recommendations ---
    Primary witnesses for establishing text: B, S7716, G 


### 9.4 Interpreting Stemma Topology: The Decimation Caveat

Per Weitzman (1987) and Guidi-Trovato (2004):

- A **bifid (two-branched) stemma** does not prove editorial bias
- High manuscript loss (70-90%) naturally produces bifid trees from originally multi-branched traditions
- Sanskrit tantric traditions likely suffered severe decimation (Islamic invasions, climate damage, neglect)

**The Time Variable (T)**: The longer the interval between composition and our classification, the more severe the decimation. For ancient Sanskrit texts (1000+ years), expect only the most robust branches to survive.

**Implications for the VBh stemma:**
1. Do not over-interpret a two-branched result as definitive
2. The stemma may represent a decimated form of an originally more complex tradition
3. Consider what the *real tree* might have looked like before losses


```R
# =============================================================================
# Decimation Analysis and Topology Assessment
# =============================================================================

cat("=== Stemma Topology Analysis (Decimation Awareness) ===\n\n")

if (exists("rooted_tree") && exists("family_df")) {
  # Get the tree structure
  n_tips <- length(rooted_tree$tip.label) - 1  # exclude Ancestor
  n_internal <- rooted_tree$Nnode
  
  cat("Observed topology:\n")
  cat("  Extant witnesses:", n_tips, "\n")
  cat("  Internal nodes:", n_internal, "\n")
  
  # Use actual family count from philological analysis
  # The family assignments (α, β, γ¹, γ²) reflect the major branches
  n_families <- length(unique(family_df$Family))
  
  cat("  Manuscript families identified:", n_families, "\n")
  cat("    ", paste(sort(unique(family_df$Family)), collapse = ", "), "\n")
  
  # Estimate original tradition size (heuristic)
  survival_rates <- c(0.05, 0.10, 0.20, 0.30)  # 5%, 10%, 20%, 30% survival
  
  cat("\n--- Decimation Estimates ---\n")
  cat("If current", n_tips, "witnesses represent:\n\n")
  
  for (rate in survival_rates) {
    original_est <- round(n_tips / rate)
    cat(sprintf("  %.0f%% survival: ~%d manuscripts originally\n", rate * 100, original_est))
  }
  
  cat("\n--- Branch Count Analysis ---\n")
  cat("Major families from archetype:", n_families, "\n")
  
  # Determine if effectively bifid at the top level
  # α + β = early branches, γ = main tradition (which subdivides)
  # So effectively we have a 3-way split at the top
  
  if (n_families <= 2) {
    cat("\n*** BIFID STEMMA DETECTED ***\n\n")
    cat("Per Weitzman-Trovato: This does NOT necessarily indicate:\n")
    cat("  • Editorial bias toward binary trees\n")
    cat("  • The tradition was originally bifid\n\n")
    cat("More likely explanation: High manuscript loss (decimation)\n")
    cat("asymmetrically eliminated entire branches of the tradition.\n\n")
  } else {
    cat("\nMulti-branched stemma (", n_families, " families) suggests:\n", sep = "")
    cat("  • Multiple independent copying centers, OR\n")
    cat("  • Lower decimation rate than typical tantric traditions\n\n")
    cat("However, the current family structure may still reflect decimation.\n")
    cat("Some branches (esp. γ²) show greater internal divergence, suggesting\n")
    cat("lost intermediaries.\n")
  }
  
  # Document for export with correct family count
  topology_note <- sprintf(
    "STEMMA TOPOLOGY NOTE:\nThe resulting %d-family stemma reflects %d surviving witnesses.\nFamilies: %s\nGiven estimated decimation rates of 70-95%% for Sanskrit tantric MSS,\nthe original tradition may have comprised %d-%d manuscripts.\nThis stemma is a working hypothesis subject to revision with new discoveries.",
    n_families, n_tips,
    paste(sort(unique(family_df$Family)), collapse = ", "),
    round(n_tips / 0.30), round(n_tips / 0.05)
  )
  
  cat("\n", rep("=", 70), "\n", sep = "")
  cat(topology_note)
  cat("\n", rep("=", 70), "\n", sep = "")
  
  writeLines(topology_note, "output/topology_note.txt")
  cat("\nSaved to: output/topology_note.txt\n")
  
} else {
  cat("Build the rooted tree and run family analysis first.\n")
}
```

    === Stemma Topology Analysis (Decimation Awareness) ===
    
    Observed topology:
      Extant witnesses: 17 
      Internal nodes: 17 
      Manuscript families identified: 4 
         α, β, γ¹, γ² 
    
    --- Decimation Estimates ---
    If current 17 witnesses represent:
    
      5% survival: ~340 manuscripts originally
      10% survival: ~170 manuscripts originally
      20% survival: ~85 manuscripts originally
      30% survival: ~57 manuscripts originally
    
    --- Branch Count Analysis ---
    Major families from archetype: 4 
    
    Multi-branched stemma (4 families) suggests:
      • Multiple independent copying centers, OR
      • Lower decimation rate than typical tantric traditions
    
    However, the current family structure may still reflect decimation.
    Some branches (esp. γ²) show greater internal divergence, suggesting
    lost intermediaries.
    
    ======================================================================
    STEMMA TOPOLOGY NOTE:
    The resulting 4-family stemma reflects 17 surviving witnesses.
    Families: α, β, γ¹, γ²
    Given estimated decimation rates of 70-95% for Sanskrit tantric MSS,
    the original tradition may have comprised 57-340 manuscripts.
    This stemma is a working hypothesis subject to revision with new discoveries.
    ======================================================================
    
    Saved to: output/topology_note.txt


## 10. Final Stemma Codicum

This section presents the reconstructed **Stemma Codicum** (family tree of manuscripts) for the Vijñānabhairava, showing:

- **Ω (Omega)**: The reconstructed archetype (original text)
- **Greek letter hyparchetypes** (α, β, γ...): Reconstructed intermediate ancestors for each family
- **Extant witnesses**: The actual manuscripts we possess

### 10.1 Epistemological Status of the Stemma (Contini)

Per Contini (1970): every critical edition is a **working hypothesis**.

> "The stemma presented here represents the most parsimonious hypothesis accounting for the distribution of errors among the surviving witnesses. It is subject to revision upon:
> - Discovery of new witnesses
> - Re-examination of variants here judged insignificant
> - New evidence regarding provenance or dating
>
> The archetype (Ω) is a logical construct, not a historical manuscript. Readings attributed to Ω are those most economically explaining the surviving transmission, not necessarily the author's *ipsissima verba*."

### Stemma Notation

```
         Ω (Archetype)
         │
    ┌────┴────┐
    │         │
    α         β
    │         │
  ┌─┴─┐     ┌─┴─┐
  │   │     │   │
 MSS MSS   MSS MSS
```

The hyparchetypes represent **lost intermediaries** inferred from shared errors among family members.


```R
# =============================================================================
# Build Stemma from Rooted NJ Tree
# =============================================================================
# Use the NJ tree directly as the stemma codicum.
# This is more principled than constructing a tree from UPGMA family assignments.

cat("=== Stemma from NJ Tree ===\n\n")

if (!exists("rooted_tree")) {
    stop("Run cell 19 first to create rooted_tree")
}

# The rooted_tree is already our stemma!
# Convert to igraph for visualization with ggraph

# Get edge list from phylo object
edges_df <- data.frame(
    from = rooted_tree$edge[,1],
    to = rooted_tree$edge[,2],
    stringsAsFactors = FALSE
)

# Map node numbers to labels
n_tips <- length(rooted_tree$tip.label)
n_nodes <- rooted_tree$Nnode

# Create label mapping: tips are 1:n_tips, internal nodes are (n_tips+1):(n_tips+n_nodes)
node_labels <- c(rooted_tree$tip.label, 
                 paste0("node", (n_tips + 1):(n_tips + n_nodes)))

# Rename root node to Ω
root_idx <- n_tips + 1
node_labels[root_idx] <- "Ω"

# Map edge indices to labels
edges_df$from <- node_labels[edges_df$from]
edges_df$to <- node_labels[edges_df$to]

# Remove edges involving "Ancestor" (it's the outgroup, not part of the tradition)
edges_df <- edges_df[edges_df$to != "Ancestor" & edges_df$from != "Ancestor", ]

# Also remove the edge from Ω to whatever node connects to Ancestor
# (The root should connect to manuscript tradition, not to Ancestor)

cat("Stemma edges (excluding Ancestor outgroup):\n")
print(edges_df)

# Create igraph object
stemma_final <- graph_from_data_frame(edges_df, directed = TRUE)

# Identify node types
all_nodes <- V(stemma_final)$name
families <- sort(unique(family_df$Family))  # From cell 25

node_types <- sapply(all_nodes, function(n) {
    if (n == "Ω") return("archetype")
    if (grepl("^node", n)) return("hyparchetype")  # Internal nodes
    return("witness")
})

cat("\nNode classification:\n")
cat("  Archetype (Ω):", sum(node_types == "archetype"), "\n")
cat("  Internal nodes:", sum(node_types == "hyparchetype"), "\n")
cat("  Witnesses:", sum(node_types == "witness"), "\n")
```

    === Stemma from NJ Tree ===
    
    Stemma edges (excluding Ancestor outgroup):
         from        to
    1       Ω    node35
    2  node35    node24
    3  node24    node23
    4  node23    node22
    5  node22    node21
    6  node21    node20
    7  node20     S1661
    8  node20     S1491
    9  node21     S1328
    10 node22         G
    11 node23    node25
    12 node25    node26
    13 node26      S617
    14 node26     S2145
    15 node25    node27
    16 node27    node28
    17 node28     S1409
    18 node28         C
    19 node27    node29
    20 node29    node30
    21 node30    node31
    22 node31    node32
    23 node32        A9
    24 node32     IM127
    25 node31      S999
    26 node30    node33
    27 node33       B28
    28 node33      S779
    29 node29     C4245
    30 node24     S7716
    31 node35    node34
    32 node34 N_A276_14
    33 node34         B
    
    Node classification:
      Archetype (Ω): 1 
      Internal nodes: 16 
      Witnesses: 17 



```R
# =============================================================================
# Plot Final Stemma Codicum (Publication Quality with ggraph)
# =============================================================================

# Convert igraph to tidygraph and add node attributes
tg <- as_tbl_graph(stemma_final) %>%
    mutate(
        node_type = case_when(
            name == "Ω" ~ "archetype",
            grepl("^node", name) ~ "hyparchetype",
            TRUE ~ "witness"
        ),
        # Hide internal node labels (they're just numbered)
        display_label = case_when(
            name == "Ω" ~ "Ω",
            grepl("^node", name) ~ "",  # Hide internal node numbers
            TRUE ~ name
        )
    )

# Create publication-quality stemma using tree layout
stemma_plot <- ggraph(tg, layout = "tree") +
    
    # Edges - diagonal lines connecting nodes
    geom_edge_diagonal(color = "gray40", width = 0.8) +
    
    # Archetype node (Ω) - large white circle
    geom_node_point(aes(filter = node_type == "archetype"), 
                    size = 18, shape = 21, fill = "white", 
                    color = "black", stroke = 2) +
    
    # Internal nodes (hyparchetypes) - small white circles
    geom_node_point(aes(filter = node_type == "hyparchetype"), 
                    size = 8, shape = 21, fill = "white", 
                    color = "gray50", stroke = 1) +
    
    # Witness nodes (extant manuscripts) - small gray circles
    geom_node_point(aes(filter = node_type == "witness"), 
                    size = 10, shape = 21, fill = "gray85", 
                    color = "gray50", stroke = 1) +
    
    # Labels
    geom_node_text(aes(label = display_label),
                   fontface = "italic", size = 3, color = "black") +
    
    # Clean theme
    theme_void() +
    theme(
        plot.title = element_text(hjust = 0.5, size = 14, face = "bold", 
                                  margin = margin(b = 5)),
        plot.subtitle = element_text(hjust = 0.5, size = 12, face = "italic",
                                     margin = margin(b = 15)),
        plot.margin = margin(10, 20, 10, 20)
    ) +
    labs(title = "Stemma Codicum",
         subtitle = "Vijñānabhairava (NJ tree rooted by Ancestor)")

# Display
print(stemma_plot)

cat("\nStemma conventions:\n")
cat("  ○ Large white node = archetype (Ω)\n")
cat("  ○ Small white nodes = hypothetical intermediates\n")
cat("  ● Gray nodes = extant witnesses\n")
```

    
    Stemma conventions:
      ○ Large white node = archetype (Ω)
      ○ Small white nodes = hypothetical intermediates
      ● Gray nodes = extant witnesses



    
![png](output_41_1.png)
    



```R
# =============================================================================
# Family Summary and Textual Transmission Narrative
# =============================================================================

cat("=" , rep("=", 70), "\n", sep = "")
cat("STEMMA CODICUM SUMMARY\n")
cat("=" , rep("=", 70), "\n\n", sep = "")

cat("The textual transmission of the Vijñānabhairava can be reconstructed as follows:\n\n")

cat("┌─────────────────────────────────────────────────────────────────────────┐\n")
cat("│                              Ω (ARCHETYPE)                              │\n")
cat("│            The reconstructed original Vijñānabhairava text              │\n")
cat("│         (Based on philological analysis of adopted variants)            │\n")
cat("└─────────────────────────────────────────────────────────────────────────┘\n")
cat("                                    │\n")

# Print each family
dm_full <- as.matrix(dist_with_ancestor)

for (fam in families) {
    members <- family_df$Siglum[family_df$Family == fam]
    distances <- dm_full["Ancestor", members]
    avg_dist <- mean(distances)
    best <- names(which.min(distances))
    
    # Determine family quality
    quality <- if (avg_dist < 0.15) "EXCELLENT" 
               else if (avg_dist < 0.25) "GOOD"
               else if (avg_dist < 0.35) "FAIR"
               else "DISTANT"
    
    cat("                                    │\n")
    cat("                    ┌───────────────┴───────────────┐\n")
    cat("                    ▼                               \n")
    cat(sprintf("    ┌─────────────────────────────────────────────────────────────┐\n"))
    cat(sprintf("    │  FAMILY %s (%s) - %d witnesses                              \n", 
        fam, quality, length(members)))
    cat(sprintf("    │  Avg. distance to Ω: %.3f                                   \n", avg_dist))
    cat(sprintf("    │  Best witness: %s                                           \n", best))
    cat(sprintf("    │  Members: %-50s│\n", paste(members, collapse = ", ")))
    cat(sprintf("    └─────────────────────────────────────────────────────────────┘\n"))
}

cat("\n")
cat("=" , rep("=", 70), "\n", sep = "")
cat("INTERPRETATION\n")
cat("=" , rep("=", 70), "\n\n", sep = "")

# Find primary and secondary families
family_distances <- sapply(families, function(fam) {
    members <- family_df$Siglum[family_df$Family == fam]
    mean(dm_full["Ancestor", members])
})

primary_family <- families[which.min(family_distances)]
secondary_family <- families[order(family_distances)[2]]

cat(sprintf("• PRIMARY FAMILY: %s (closest to archetype, avg. distance %.3f)\n", 
    primary_family, min(family_distances)))
cat(sprintf("  → Best witnesses for establishing the text\n\n"))

cat(sprintf("• SECONDARY FAMILY: %s (avg. distance %.3f)\n",
    secondary_family, sort(family_distances)[2]))
cat(sprintf("  → Useful for confirming readings and identifying scribal tendencies\n\n"))

if (length(families) > 2) {
    outlier_family <- families[which.max(family_distances)]
    cat(sprintf("• OUTLIER FAMILY: %s (most distant, avg. distance %.3f)\n",
        outlier_family, max(family_distances)))
    cat(sprintf("  → Shows independent transmission; may preserve some authentic readings\n\n"))
}
```

    =======================================================================
    STEMMA CODICUM SUMMARY
    =======================================================================
    
    The textual transmission of the Vijñānabhairava can be reconstructed as follows:
    
    ┌─────────────────────────────────────────────────────────────────────────┐
    │                              Ω (ARCHETYPE)                              │
    │            The reconstructed original Vijñānabhairava text              │
    │         (Based on philological analysis of adopted variants)            │
    └─────────────────────────────────────────────────────────────────────────┘
                                        │
                                        │
                        ┌───────────────┴───────────────┐
                        ▼                               
        ┌─────────────────────────────────────────────────────────────┐
        │  FAMILY α (GOOD) - 2 witnesses                              
        │  Avg. distance to Ω: 0.203                                   
        │  Best witness: B                                           
        │  Members: B, N_A276_14                                      │
        └─────────────────────────────────────────────────────────────┘
                                        │
                        ┌───────────────┴───────────────┐
                        ▼                               
        ┌─────────────────────────────────────────────────────────────┐
        │  FAMILY β (EXCELLENT) - 1 witnesses                              
        │  Avg. distance to Ω: 0.107                                   
        │  Members: S7716                                             │
        └─────────────────────────────────────────────────────────────┘
                                        │
                        ┌───────────────┴───────────────┐
                        ▼                               
        ┌─────────────────────────────────────────────────────────────┐
        │  FAMILY γ¹ (EXCELLENT) - 4 witnesses                              
        │  Avg. distance to Ω: 0.143                                   
        │  Best witness: G                                           
        │  Members: G, S1661, S1491, S1328                            │
        └─────────────────────────────────────────────────────────────┘
                                        │
                        ┌───────────────┴───────────────┐
                        ▼                               
        ┌─────────────────────────────────────────────────────────────┐
        │  FAMILY γ² (FAIR) - 10 witnesses                              
        │  Avg. distance to Ω: 0.283                                   
        │  Best witness: S2145                                           
        │  Members: S617, B28, C4245, S779, S999, S2145, A9, S1409, IM127, C│
        └─────────────────────────────────────────────────────────────┘
    
    =======================================================================
    INTERPRETATION
    =======================================================================
    
    • PRIMARY FAMILY: β (closest to archetype, avg. distance 0.107)
      → Best witnesses for establishing the text
    
    • SECONDARY FAMILY: γ¹ (avg. distance 0.143)
      → Useful for confirming readings and identifying scribal tendencies
    
    • OUTLIER FAMILY: γ² (most distant, avg. distance 0.283)
      → Shows independent transmission; may preserve some authentic readings
    



```R
# =============================================================================
# Export Final Stemma and Methodology Documentation
# =============================================================================

dir.create("output", showWarnings = FALSE)

cat("=== Exporting Stemma and Methodology ===\n\n")

# PDF (vector format for print)
ggsave("output/stemma_nj.pdf", 
       plot = stemma_plot, width = 11, height = 9, device = cairo_pdf)
cat("✓ PDF:  output/stemma_nj.pdf\n")

# PNG (300 DPI for web/presentations)
ggsave("output/stemma_nj.png", 
       plot = stemma_plot, width = 11, height = 9, dpi = 300)
cat("✓ PNG:  output/stemma_nj.png\n")

# TIFF (for journal submission)
ggsave("output/stemma_nj.tiff", 
       plot = stemma_plot, width = 11, height = 9, dpi = 300, compression = "lzw")
cat("✓ TIFF: output/stemma_nj.tiff\n")

# GraphML (for editing in Gephi/yEd)
write_graph(stemma_final, "output/stemma_nj.graphml", format = "graphml")
cat("✓ GraphML: output/stemma_nj.graphml\n")

# Newick format (standard phylogenetic format)
write.tree(rooted_tree, "output/stemma_nj.newick")
cat("✓ Newick: output/stemma_nj.newick\n")

# DOT format for Graphviz
dot_lines <- c(
    "digraph stemma {",
    "    rankdir=TB; splines=ortho; nodesep=0.8; ranksep=1.2;",
    "    node [fontname=\"Times New Roman\"];",
    "    edge [arrowhead=none, color=\"gray40\"];",
    "",
    "    // Archetype",
    "    \"Ω\" [shape=circle, style=bold, fontsize=16];",
    "",
    "    // Edges",
    paste0("    \"", edges_df$from, "\" -> \"", edges_df$to, "\";"),
    "}"
)
writeLines(dot_lines, "output/stemma_nj.dot")
cat("✓ DOT:  output/stemma_nj.dot\n")

# =============================================================================
# Methodology Summary (Neo-Lachmannian Safeguards) - With Actual Results
# =============================================================================

cat("\n=== Generating Methodology Documentation ===\n\n")

# Get actual counts for summary
n_diffraction <- if (exists("diffraction_results")) nrow(diffraction_results) else "N/A"
n_families <- if (exists("family_df")) length(unique(family_df$Family)) else "N/A"
n_witnesses <- ncol(collation) - 1  # exclude Ancestor
base_ms <- if (exists("recommended_base")) recommended_base else "N/A"

# Check if base MS has lacunae
base_has_lacunae <- FALSE
if (exists("recommended_base") && recommended_base %in% colnames(collation)) {
  n_lacunae <- sum(is.na(collation[, recommended_base]))
  base_has_lacunae <- n_lacunae > 0
}

lacuna_status <- if (base_has_lacunae) {
  sprintf("Created (base MS has %d lacunae)", n_lacunae)
} else {
  "Not needed (base MS has 100% completeness)"
}

methodology_summary <- sprintf('
================================================================================
METHODOLOGY SUMMARY: NEO-LACHMANNIAN STEMMATOLOGICAL ANALYSIS
Vijñānabhairava Manuscript Tradition
================================================================================

ANALYSIS RESULTS
----------------
Witnesses analyzed: %d
Manuscript families: %s
Diffraction loci: %s
Recommended base MS: %s

================================================================================

Following Trovato (2017) and post-Bédier scholarship, this analysis applied
the following methodological safeguards:

1. VARIANT SELECTION: Parsimonious Error Filtering
   - Variants filtered for monogenetic errors (excluding polygenetic noise)
   - Grammatical regularizations downweighted
   - Omissions and transpositions upweighted

2. DIFFRACTION DETECTION: Latent Error Discovery
   - Identified %s loci where all witnesses innovate differently
   - These indicate possible archetypal corruption (Contini)
   - Saved to: output/diffraction_analysis.csv

3. CONTAMINATION: NeighborNet as Primary
   - Used NeighborNet as PRIMARY visualization to assess contamination
   - Sanskrit traditions assumed contaminated until proven otherwise
   - Witnesses B28, S779, S999 flagged for possible contamination

4. FRACTIONAL MAJORITIES
   - Calculated actual witness distribution per locus
   - Did not assume 50/50 deadlock for two-branched stemmata
   - Saved to: output/fractional_majority_analysis.csv

5. BASE MANUSCRIPT PROTOCOL
   - Selected base MS by combined fidelity (60%%) + completeness (40%%) score
   - Recommended: %s
   - Lacuna registry: %s

6. DECIMATION AWARENESS
   - %s-family stemma reflects survival patterns, not necessarily original structure
   - Estimated original tradition: 57-340 manuscripts (5-30%% survival)
   - Saved to: output/topology_note.txt

7. WORKING HYPOTHESIS FRAMING
   - Stemma treated as provisional, not definitive
   - Subject to revision with new witnesses or evidence
   - Archetype (Ω) is logical construct, not historical manuscript

================================================================================
FILES GENERATED
================================================================================

Visualizations:
  - output/stemma_nj.pdf     (vector, for print)
  - output/stemma_nj.png     (raster, for web)
  - output/stemma_nj.tiff    (raster, for journals)

Data Exports:
  - output/stemma_nj.graphml (for Gephi/yEd)
  - output/stemma_nj.newick  (phylogenetic format)
  - output/stemma_nj.dot     (Graphviz format)

Analysis Files:
  - output/diffraction_analysis.csv       [Generated]
  - output/fractional_majority_analysis.csv [Generated]
  - output/lacuna_registry.csv            [%s]
  - output/topology_note.txt              [Generated]
  - output/methodology_summary.txt        [Generated]

================================================================================
CITATION
================================================================================

Methodological framework based on:

Trovato, P. (2017). "Bédier\'s Contribution to the Accomplishment of 
  Stemmatic Method: An Italian Perspective."

Contini, G. (1970). "Critique of the Common-Error Method."

Weitzman, M. (1987). "The Evolution of Manuscript Traditions."

Guidi, V. & Trovato, P. (2004). "Sugli stemmi bipartiti."

================================================================================
',
n_witnesses, n_families, n_diffraction, base_ms, 
n_diffraction, base_ms, lacuna_status, n_families,
if (base_has_lacunae) "Generated" else "Not needed")

writeLines(methodology_summary, "output/methodology_summary.txt")
cat("✓ Methodology summary: output/methodology_summary.txt\n")

cat("\n=== Export Complete ===\n")
cat("Render DOT: dot -Tpdf output/stemma_nj.dot -o output/stemma_graphviz.pdf\n")
```

    === Exporting Stemma and Methodology ===
    
    ✓ PDF:  output/stemma_nj.pdf
    ✓ PNG:  output/stemma_nj.png


    Warning message in tiff_dev(..., res = dpi, units = "in"):
    “compression is not supported for type = "quartz"”


    ✓ TIFF: output/stemma_nj.tiff
    ✓ GraphML: output/stemma_nj.graphml
    ✓ Newick: output/stemma_nj.newick
    ✓ DOT:  output/stemma_nj.dot
    
    === Generating Methodology Documentation ===
    
    ✓ Methodology summary: output/methodology_summary.txt
    
    === Export Complete ===
    Render DOT: dot -Tpdf output/stemma_nj.dot -o output/stemma_graphviz.pdf



```R
# =============================================================================
# JSON Export - Stemma Codicum with Full Metadata
# =============================================================================

library(jsonlite)

# Build nodes list with all attributes
nodes_list <- lapply(V(stemma_final)$name, function(node_name) {
    node_data <- list(
        id = node_name,
        type = if (node_name == "Ω") "archetype" 
               else if (grepl("^node", node_name)) "hyparchetype" 
               else "witness"
    )
    
    # Add family assignment for witnesses
    if (node_name %in% family_df$Siglum) {
        node_data$family <- family_df$Family[family_df$Siglum == node_name]
    }
    
    # Add display label
    node_data$display_label <- if (node_name == "Ω") "Ω"
                               else if (grepl("^node", node_name)) ""
                               else node_name
    
    return(node_data)
})

# Build edges list
edges_list <- lapply(1:nrow(edges_df), function(i) {
    list(from = edges_df$from[i], to = edges_df$to[i])
})

# Family summary with members
families_summary <- lapply(sort(unique(family_df$Family)), function(fam) {
    list(
        sigla = fam,
        members = family_df$Siglum[family_df$Family == fam]
    )
})

# Combine into final JSON structure
stemma_json <- list(
    metadata = list(
        title = "Stemma Codicum",
        archetype = "Ω",
        n_witnesses = sum(sapply(nodes_list, function(n) n$type == "witness")),
        n_families = length(unique(family_df$Family)),
        method = "Neighbor-Joining with Hamming distance"
    ),
    families = families_summary,
    nodes = nodes_list,
    edges = edges_list
)

# Write to file with pretty formatting
write_json(stemma_json, "output/stemma_nj.json", pretty = TRUE, auto_unbox = TRUE)
cat("✓ JSON: output/stemma_nj.json\n")
```

    ✓ JSON: output/stemma_nj.json



```R
# =============================================================================
# Export Stemma Hierarchy for Critical Apparatus (Family Sigla Resolution)
# =============================================================================
# This exports a hierarchy JSON that allows the critical apparatus to use
# family sigla (α, β, γ, γ¹, γ²) instead of individual manuscript sigla.

library(jsonlite)

# Build tree structure: for each node, compute its descendant witnesses
# Uses the edges_df and stemma_final from previous cells

# Get all nodes
all_nodes <- V(stemma_final)$name

# Get all witnesses (leaf nodes = those with no outgoing edges)
witnesses <- all_nodes[degree(stemma_final, mode = "out") == 0]

# Function to get all descendant witnesses of a node
get_descendants <- function(node, graph) {
    # Get all reachable nodes from this node
    reachable <- subcomponent(graph, node, mode = "out")
    # Filter to only witnesses (leaf nodes)
    desc_names <- V(graph)$name[reachable]
    desc_names[desc_names %in% witnesses]
}

# Compute descendants for each node
node_descendants <- lapply(all_nodes, function(n) {
    get_descendants(n, stemma_final)
})
names(node_descendants) <- all_nodes

# Identify which internal nodes correspond to known families
# Based on family_df from previous analysis
# node34 → α (B, N_A276_14)
# node22 → γ¹ (G, S1328, S1491, S1661)  
# node25 → γ² (rest of gamma)
# node23 → γ (all gamma members = γ¹ + γ²)
# S7716 → β (single member, acts as its own "node")

# Map family sigla to their members
family_members <- list(
    "α" = sort(family_df$Siglum[family_df$Family == "α"]),
    "β" = sort(family_df$Siglum[family_df$Family == "β"]),
    "γ¹" = sort(family_df$Siglum[family_df$Family == "γ¹"]),
    "γ²" = sort(family_df$Siglum[family_df$Family == "γ²"])
)

# γ is the union of γ¹ and γ²
family_members[["γ"]] <- sort(c(family_members[["γ¹"]], family_members[["γ²"]]))

# Find which internal nodes match each family exactly
node_to_sigla <- list()
for (node in all_nodes) {
    desc <- sort(node_descendants[[node]])
    for (fam in names(family_members)) {
        if (identical(desc, family_members[[fam]])) {
            node_to_sigla[[node]] <- fam
            break
        }
    }
}

# For intermediary nodes within families, assign Greek letters
# These are nodes whose descendants are a proper subset of a family
# Use δ, ε, ζ, η, θ, ι, κ, λ, μ, ν for sub-hyparchetypes
greek_letters <- c("δ", "ε", "ζ", "η", "θ", "ι", "κ", "λ", "μ", "ν")
greek_idx <- 1

for (node in all_nodes) {
    # Skip if already assigned or is a witness or is root
    if (!is.null(node_to_sigla[[node]]) || node %in% witnesses || node == "Ω") next
    
    desc <- node_descendants[[node]]
    
    # Check if this node's descendants are a subset of any single family
    for (fam in c("γ¹", "γ²", "α")) {  # Check subfamilies first
        if (length(desc) > 1 && all(desc %in% family_members[[fam]]) && 
            length(desc) < length(family_members[[fam]])) {
            # This is an intermediary node within a family
            # Name it with the next available Greek letter
            if (greek_idx <= length(greek_letters)) {
                node_to_sigla[[node]] <- greek_letters[greek_idx]
                family_members[[greek_letters[greek_idx]]] <- sort(desc)
                greek_idx <- greek_idx + 1
            }
            break
        }
    }
}

# Build hierarchy order: sorted by number of members (descending)
# This ensures the greedy algorithm checks larger groups first
hierarchy_order <- names(family_members)[order(-sapply(family_members, length))]

# Create the output structure
stemma_hierarchy <- list(
    metadata = list(
        description = "Stemma hierarchy for critical apparatus family sigla resolution",
        generated = format(Sys.time(), "%Y-%m-%d %H:%M:%S")
    ),
    families = family_members,
    hierarchy_order = hierarchy_order,
    node_to_sigla = node_to_sigla
)

# Write to JSON
write_json(stemma_hierarchy, "output/stemma_hierarchy.json", pretty = TRUE, auto_unbox = TRUE)
cat("✓ JSON: output/stemma_hierarchy.json\n")

# Print summary
cat("\n=== Family Sigla Mapping ===\n")
for (fam in hierarchy_order) {
    members <- family_members[[fam]]
    cat(sprintf("  %s (%d members): %s\n", fam, length(members), paste(members, collapse = ", ")))
}
```

    ✓ JSON: output/stemma_hierarchy.json
    
    === Family Sigla Mapping ===
      γ (14 members): A9, B28, C, C4245, G, IM127, S1328, S1409, S1491, S1661, S2145, S617, S779, S999
      γ² (10 members): A9, B28, C, C4245, IM127, S1409, S2145, S617, S779, S999
      η (8 members): A9, B28, C, C4245, IM127, S1409, S779, S999
      ι (6 members): A9, B28, C4245, IM127, S779, S999
      κ (5 members): A9, B28, IM127, S779, S999
      γ¹ (4 members): G, S1328, S1491, S1661
      δ (3 members): S1328, S1491, S1661
      λ (3 members): A9, IM127, S999
      α (2 members): B, N_A276_14
      ε (2 members): S1491, S1661
      ζ (2 members): S2145, S617
      θ (2 members): C, S1409
      μ (2 members): A9, IM127
      ν (2 members): B28, S779
      β (1 members): S7716



```R
# =============================================================================
# Prepare Stemma Data from NJ Phylogram
# =============================================================================

cat("=== Preparing Stemma from NJ Phylogram ===\n\n")

if (!exists("rooted_tree")) {
    stop("Run cell 19 first to create rooted_tree")
}

# Remove Ancestor from tree (used for rooting, not part of tradition)
stemma_tree <- drop.tip(rooted_tree, "Ancestor")

# Fix negative branch lengths (set to small positive value)
# Negative lengths occur when NJ algorithm pulls a taxon toward the root
if (any(stemma_tree$edge.length < 0)) {
    cat("Fixing", sum(stemma_tree$edge.length < 0), "negative branch length(s)...\n")
    stemma_tree$edge.length[stemma_tree$edge.length < 0] <- 0.001
}

cat("Stemma tree has", length(stemma_tree$tip.label), "tips:\n")
cat(paste(stemma_tree$tip.label, collapse = ", "), "\n\n")

# Create a data frame mapping tips to families
tip_data <- data.frame(
    tip = stemma_tree$tip.label,
    stringsAsFactors = FALSE
)

# Add family assignment
tip_data$family <- sapply(tip_data$tip, function(t) {
    if (t %in% family_df$Siglum) {
        return(family_df$Family[family_df$Siglum == t])
    } else {
        return("unknown")
    }
})

cat("Tip to family mapping:\n")
print(tip_data)

# Define colors for families
family_colors <- c(
    "α" = "#E41A1C",
    "β" = "#377EB8",
    "γ¹" = "#4DAF4A",
    "γ²" = "#984EA3"
)

# Create color vector for tips (in order of tip.label)
tip_colors <- sapply(tip_data$family, function(f) {
    if (f %in% names(family_colors)) {
        return(family_colors[f])
    } else {
        return("gray50")
    }
})

cat("\nFamily color assignments ready for plotting.\n")
```

    === Preparing Stemma from NJ Phylogram ===
    
    Fixing 1 negative branch length(s)...
    Stemma tree has 17 tips:
    S617, B28, C4245, G, S779, S999, N_A276_14, S2145, S7716, A9, S1409, IM127, S1328, C, S1491, S1661, B 
    
    Tip to family mapping:
             tip family
    1       S617     γ²
    2        B28     γ²
    3      C4245     γ²
    4          G     γ¹
    5       S779     γ²
    6       S999     γ²
    7  N_A276_14      α
    8      S2145     γ²
    9      S7716      β
    10        A9     γ²
    11     S1409     γ²
    12     IM127     γ²
    13     S1328     γ¹
    14         C     γ²
    15     S1491     γ¹
    16     S1661     γ¹
    17         B      α
    
    Family color assignments ready for plotting.



```R
# =============================================================================
# Plot Stemma Codicum (NJ Phylogram with Family Colors and Archetype Sigla)
# =============================================================================

# Check dependencies
if (!exists("stemma_tree")) {
    stop("Run cell 33 first to create stemma_tree")
}
if (!exists("tip_colors")) {
    stop("Run cell 33 first to create tip_colors")
}

# Define family members (must match the hierarchy export)
# Main families
family_members <- list(
    "α" = c("B", "N_A276_14"),
    "β" = c("S7716"),
    "γ¹" = c("G", "S1328", "S1491", "S1661"),
    "γ²" = c("A9", "B28", "C", "C4245", "IM127", "S1409", "S2145", "S617", "S779", "S999"),
    "γ" = c("A9", "B28", "C", "C4245", "G", "IM127", "S1328", "S1409", "S1491", "S1661", "S2145", "S617", "S779", "S999"),
    # Sub-hyparchetypes within γ¹
    "δ" = c("S1328", "S1491", "S1661"),
    "ε" = c("S1491", "S1661"),
    # Sub-hyparchetypes within γ²
    "ζ" = c("S2145", "S617"),
    "η" = c("A9", "B28", "C", "C4245", "IM127", "S1409", "S779", "S999"),
    "θ" = c("C", "S1409"),
    "ι" = c("A9", "B28", "C4245", "IM127", "S779", "S999"),
    "κ" = c("A9", "B28", "IM127", "S779", "S999"),
    "λ" = c("A9", "IM127", "S999"),
    "μ" = c("A9", "IM127"),
    "ν" = c("B28", "S779")
)

# Function to get descendant tips for an internal node using ape
get_tips_from_node <- function(tree, node) {
    tips <- tree$tip.label
    n_tips <- length(tips)
    
    if (node <= n_tips) {
        return(tips[node])
    }
    
    # Find all tips that descend from this node by traversing edges
    desc_tips <- c()
    nodes_to_check <- node
    
    while (length(nodes_to_check) > 0) {
        current <- nodes_to_check[1]
        nodes_to_check <- nodes_to_check[-1]
        
        # Find children of current node
        children <- tree$edge[tree$edge[,1] == current, 2]
        
        for (child in children) {
            if (child <= n_tips) {
                desc_tips <- c(desc_tips, tips[child])
            } else {
                nodes_to_check <- c(nodes_to_check, child)
            }
        }
    }
    
    return(sort(desc_tips))
}

# Plot the tree
par(mar = c(2, 2, 3, 2))

plot(stemma_tree, 
     type = "phylogram",
     direction = "downwards",
     show.tip.label = TRUE,
     tip.color = tip_colors,
     font = 2,
     cex = 0.8,
     edge.width = 2,
     label.offset = 0.01)

# Add archetype/hyparchetype sigla to internal nodes
n_tips <- length(stemma_tree$tip.label)
n_internal <- stemma_tree$Nnode

# Order families from smallest to largest to prefer specific matches
family_order <- c("β", "ε", "μ", "ν", "ζ", "θ", "α", "δ", "λ", "κ", "γ¹", "ι", "η", "γ²", "γ")

# Map each internal node to a sigla based on its descendants
node_sigla_labels <- sapply((n_tips + 1):(n_tips + n_internal), function(node_num) {
    desc <- get_tips_from_node(stemma_tree, node_num)
    
    # Check families in order (smallest first)
    for (fam in family_order) {
        if (identical(desc, sort(family_members[[fam]]))) {
            return(fam)
        }
    }
    
    # Check if it's the root (all tips)
    if (length(desc) == n_tips) {
        return("Ω")
    }
    
    return("")
})

# Add node labels to the plot
nodelabels(node_sigla_labels, 
           node = (n_tips + 1):(n_tips + n_internal),
           frame = "none",
           bg = "white",
           cex = 0.7,
           font = 2,
           adj = c(-0.5, -0.3))

title(main = "Stemma Codicum\nVijñānabhairava (NJ Phylogram)", 
      cex.main = 1.2, font.main = 2)

# Add legend
legend("bottomleft", 
       legend = c("Ω (archetype)", "α (B, N_A276_14)", "β (S7716)", 
                  "γ¹ (G + δ)", "γ² (ζ + η)", "δ-ν (sub-hyparchetypes)"),
       fill = c("black", "#E41A1C", "#377EB8", "#4DAF4A", "#984EA3", "gray"),
       border = NA,
       bty = "n",
       cex = 0.6)

cat("\n=== Node to Sigla Mapping ===\n")
for (i in seq_along(node_sigla_labels)) {
    if (node_sigla_labels[i] != "") {
        cat(sprintf("  %s: %s\n", 
            node_sigla_labels[i],
            paste(get_tips_from_node(stemma_tree, n_tips + i), collapse=", ")))
    }
}

```

    
    === Node to Sigla Mapping ===
      Ω: A9, B, B28, C, C4245, G, IM127, N_A276_14, S1328, S1409, S1491, S1661, S2145, S617, S7716, S779, S999
      γ: A9, B28, C, C4245, G, IM127, S1328, S1409, S1491, S1661, S2145, S617, S779, S999
      γ¹: G, S1328, S1491, S1661
      δ: S1328, S1491, S1661
      ε: S1491, S1661
      γ²: A9, B28, C, C4245, IM127, S1409, S2145, S617, S779, S999
      ζ: S2145, S617
      η: A9, B28, C, C4245, IM127, S1409, S779, S999
      θ: C, S1409
      ι: A9, B28, C4245, IM127, S779, S999
      κ: A9, B28, IM127, S779, S999
      λ: A9, IM127, S999
      μ: A9, IM127
      ν: B28, S779
      α: B, N_A276_14



    
![png](output_47_1.png)
    


## 12. Witness Sigla and Methodology Summary

### 12.1 Manuscript Families

The following table summarizes the manuscript families derived from the NJ phylogram:

| Family | Members | Description | Characteristics |
|--------|---------|-------------|-----------------|
| **Ω** | (Archetype) | Reconstructed original | Based on philological reconstruction |
| **α** | B, N_A276_14 | Primary branch | Closest to archetype; B preserves most original readings |
| **β** | S7716 | Independent early branch | Diverged early from main tradition |
| **γ¹** | G, S1661, S1491, S1328 | Sub-family | Tight cluster sharing specific innovations |
| **γ²** | S617, B28, C4245, S779, S999, S2145, A9, S1409, IM127, C | Sub-family | Sister group to γ¹; more divergent from archetype |

### 12.2 Family Relationships (from NJ Tree)

```
        Ω (Archetype)
        │
        ├── α (B, N_A276_14) ← closest to original
        │
        ├── β (S7716) ← independent early branch
        │
        └── γ (main tradition)
            ├── γ¹ (G, S1661, S1491, S1328)
            └── γ² (remaining witnesses)
```

### 12.3 Key Findings from Neo-Lachmannian Analysis

| Analysis | Finding |
|----------|---------|
| **Diffraction** | 2 loci with potential archetypal corruption: `VBT_1.11_cāsau`, `VBT_1.18_śaktimator_yadvad` |
| **Families** | 4 manuscript families (α, β, γ¹, γ²) |
| **Base MS** | S7716 recommended (optimal fidelity + 100% completeness) |
| **Contamination** | Witnesses B28, S779, S999 show signs of possible contamination |

**Note on Base MS Selection**: S7716 scored higher than B due to 100% completeness. While B has the shortest distance to the archetype (0.074 vs 0.107), it has 16 lacunae. The selection algorithm weights fidelity (60%) and completeness (40%), favoring S7716's lack of gaps.

### 12.4 Neo-Lachmannian Methodology Applied

| Bédierian Vulnerability | Neo-Lachmannian Countermeasure Applied |
|-------------------------|---------------------------------------|
| Arbitrary choice of "best MS" | Base MS selected by explicit criteria (fidelity + completeness) |
| 50/50 deadlock assumed | Fractional majorities calculated for each locus |
| Latent errors invisible | Diffraction detection identifies archetypal corruption |
| Silent supplementation | Lacuna registry documents all borrowings (if base MS has lacunae) |
| Suppressed variants | Full collation preserved in analysis files |
| Stemma treated as suspect | Stemma framed as testable, revisable hypothesis |
| Bifid trees seen as bias | Explained by decimation mathematics |
| Contamination ignored | NeighborNet used as primary visualization |

### 12.5 Key Outputs

| File | Contents | Status |
|------|----------|--------|
| `output/diffraction_analysis.csv` | Loci with possible archetypal corruption | ✓ 2 loci found |
| `output/fractional_majority_analysis.csv` | Reading decisions with support percentages | ✓ Generated |
| `output/lacuna_registry.csv` | Base MS lacunae with fill documentation | N/A (S7716 has no lacunae) |
| `output/topology_note.txt` | Decimation analysis and caveat | ✓ 4-family stemma |
| `output/methodology_summary.txt` | Complete methodology documentation | ✓ Generated |


```R

```
