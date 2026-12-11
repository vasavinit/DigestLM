
# DigestLM: Predicting Protease Cleavage Sites with Machine Learning and Protein Language Models

DigestLM is a computational bioinformatics project investigating how protein sequence context and pretrained protein language model representations influence the prediction of **trypsin cleavage-site annotations**.

Using data curated from the MEROPS peptidase database, the project compares biochemical specificity rules, one-hot-encoded sequence models, neural networks, and representations extracted from the pretrained ESM-2 protein language model.

## 1. Project Overview

Trypsin is a serine protease that preferentially cleaves peptide bonds after lysine (K) and arginine (R), with cleavage commonly inhibited when the following residue is proline (P).

However, not every potential K/R cleavage site in a protein is reported as cleaved in experimental databases.

DigestLM investigates whether the surrounding amino acid sequence can help distinguish experimentally reported cleavage sites from candidate positions without reported cleavage annotations.

The project explores three aspects:

- **Sequence context:** How does extending the sequence window from 8 to 64 amino acids influence prediction?
- **Model complexity:** Do neural networks outperform simpler logistic regression models?
- **Protein language models:** Do pretrained ESM-2 representations provide an advantage over conventional one-hot encoding?

> **Important:** This is a positive–unlabeled learning problem. Sites without MEROPS cleavage annotations are not experimentally confirmed negatives. Model scores therefore reflect prediction of annotation status, not calibrated biological cleavage probabilities.

## 2. Dataset Construction

### Data Source

Cleavage annotations and substrate protein sequences were obtained from the [MEROPS peptidase database](https://www.ebi.ac.uk/merops/) and processed using MySQL, SQL, and Python.

The analysis focuses on trypsin 1 (MEROPS identifier `S01.151`).

### Data Preprocessing

The preprocessing workflow involved:

1. Extracting trypsin cleavage records and matching them to substrate protein sequences.
2. Generating eight-residue windows around the cleavage bond (P4–P4′).
3. Checking cleavage positions against annotated P1 and P1′ residues.
4. Removing ambiguous amino acid windows and inconsistent annotations.
5. Restricting candidate cleavage positions to sites with lysine or arginine at P1.
6. Labeling sequence-verified MEROPS cleavage records as positives and other candidate K/R positions as unlabeled.

The label `validated_positive` refers to records passing the project's sequence and coordinate validation checks.

### Final Dataset

| Property | Count |
|---|---:|
| Unique substrate proteins | 2,862 |
| Candidate K/R cleavage positions | 196,723 |
| Sequence-validated positive annotations | 17,945 |
| Unlabeled candidate positions | 178,776 |
| Reported but unvalidated positions | 2 |

The two reported-but-unvalidated positions were excluded from model training and evaluation.

### Preventing Sequence Leakage

To reduce similarity between the training and evaluation proteins, substrate sequences were clustered using [MMseqs2](https://github.com/soedinglab/MMseqs2) with a minimum sequence identity of 50% and sequence coverage threshold of 80%.

The resulting 2,259 clusters were assigned to training, validation, and test sets, keeping members of each cluster within the same split.

| Split | Candidate positions used |
|---|---:|
| Training | 140,971 |
| Validation | 27,274 |
| Test | 28,476 |

The test split was held out during model development and used only for the final evaluation.

## 3. Modeling Approaches

Five approaches were included in the final evaluation.

### 3.1 Biochemical Specificity Rule

A simple rule-based baseline predicts a candidate position as positive when the residue immediately following K/R is not proline.

### 3.2 One-Hot Logistic Regression

Amino acids at each sequence position were encoded using positional one-hot encoding.

Logistic regression models were developed using both 8-residue and 64-residue sequence contexts.

### 3.3 Feedforward Neural Network

A small multilayer perceptron (MLP) was trained on the eight-residue one-hot representations.

**Architecture:**

- Input: 142 features
- Hidden layer: 32 neurons with ReLU activation
- Dropout: 0.2
- Output: Single logit

**Training configuration:**

- Loss: Binary cross-entropy with logits
- Optimizer: Adam
- Learning rate: 0.001
- Batch size: 256
- Maximum epochs: 20
- Final random seed: 42
- Checkpoint selection: Highest validation Average Precision

### 3.4 ESM-2 Protein Language Model

Pretrained representations were extracted using [`facebook/esm2_t6_8M_UR50D`](https://huggingface.co/facebook/esm2_t6_8M_UR50D), an ESM-2 model with approximately 8 million parameters.

Sequence windows were passed through the frozen encoder. The contextual embeddings corresponding to the P1 and P1′ residues were concatenated into a 640-dimensional representation.

A logistic regression classifier was then trained on these embeddings, using training-set standardization.

The final ESM-2 experiment used up to 64 amino acids surrounding each candidate cleavage bond.

## 4. Results

### 4.1 Final Held-Out Test Performance

All five frozen models were evaluated on the same MMseqs2 cluster-held-out test dataset.

| Model | Average Precision | ROC-AUC |
|---|---:|---:|
| Biochemical specificity rule | 0.1029 | 0.5246 |
| 8-aa one-hot logistic regression | 0.1803 | 0.7034 |
| 8-aa one-hot MLP | 0.1795 | 0.7022 |
| 64-aa ESM-2 + logistic regression | 0.2161 | 0.7316 |
| **64-aa one-hot logistic regression** | **0.2586** | **0.7657** |

Positive-label prevalence in the held-out test set was **9.83%**.

The 64-aa one-hot logistic regression achieved the highest observed performance.

Its Average Precision of 0.2586 was approximately 2.63 times the test-set positive-label prevalence.

![Final test performance with 95% confidence intervals](project/results/figures/final_test_performance.png)

The precision-recall curves below illustrate the trade-off between precision and recall for the five models on the held-out test set.

![Held-out test precision-recall curves](project/results/figures/precision_recall_curves.png)

### 4.2 Effect of Sequence Context

The effect of increasing context length was evaluated using one-hot logistic regression.

| Context length | Validation AP | Validation ROC-AUC |
|---|---:|---:|
| 8 aa | 0.1643 | 0.7135 |
| 16 aa | 0.2004 | 0.7568 |
| 32 aa | 0.2133 | 0.7651 |
| 64 aa | 0.2155 | 0.7657 |

Increasing sequence context substantially improved predictive performance, particularly between 8 and 32 amino acids.

Performance gains became smaller beyond 32 residues.

![Effect of sequence context length on validation AP](project/results/figures/context_length_performance.png)

### 4.3 Robustness: Unseen Cleavage Windows

An additional evaluation excluded test sites whose exact eight-residue windows had appeared in the training or validation data.

The best-performing 64-aa one-hot model retained similar performance:

| Metric | Full test set | Unseen-window subset |
|---|---:|---:|
| Average Precision | 0.2586 | 0.2572 |
| ROC-AUC | 0.7657 | 0.7643 |

This indicates that the observed performance was not primarily dependent on exact eight-residue window overlap across splits.

### 4.4 Uncertainty Estimation

Uncertainty was estimated using 300 bootstrap resamples of the held-out MMseqs2 protein clusters.

| Model | Test AP | Approximate 95% AP CI |
|---|---:|---:|
| Biochemical rule | 0.1029 | 0.0836–0.1315 |
| 8-aa logistic regression | 0.1803 | 0.1472–0.2288 |
| 8-aa small MLP | 0.1795 | 0.1469–0.2277 |
| 64-aa ESM-2 logistic regression | 0.2161 | 0.1783–0.2599 |
| **64-aa one-hot logistic regression** | **0.2586** | **0.2177–0.3132** |

The intervals reflect uncertainty under cluster-level resampling. They should not be interpreted as accounting for all sources of dataset bias or uncertainty.


## 5. Discussion

Three main findings emerged from this study.

### 5.1 Extended Sequence Context Is Informative

Models using longer amino acid windows performed better than those using only the immediate P4–P4′ cleavage motif.

This indicates that sequence information beyond the immediate cleavage bond is associated with whether candidate sites are represented among MEROPS cleavage annotations.

The improvement was largest when increasing the window from 8 to 16 residues, with diminishing returns beyond 32 residues.

### 5.2 Increased Model Complexity Did Not Necessarily Improve Performance

The small neural network performed similarly to the eight-residue logistic regression baseline.

On the held-out test set:

- Logistic regression AP: 0.1803
- Small MLP AP: 0.1795

This suggests that a simple linear classifier was competitive for the eight-residue representation.

### 5.3 Pretrained Protein Language Model Representations Did Not Outperform the Strongest Conventional Baseline

The 64-aa ESM-2 model improved over the shorter-context models, but the 64-aa one-hot logistic regression achieved higher test AP and ROC-AUC.

This result does not imply that protein language models are inherently unsuitable for protease cleavage prediction.

Different embedding extraction strategies, larger models, fine-tuning, or longer protein contexts could produce different results.

Importantly, ESM-2 was evaluated using the concatenated contextual embeddings of the P1 and P1′ residues, whereas the one-hot model explicitly represented all 64 sequence positions.

## 6. Limitations

Several limitations are important when interpreting these results.

- **Positive-unlabeled data:** Unreported candidate sites are not experimentally verified non-cleavage sites.
- **Experimental ascertainment bias:** MEROPS annotations reflect available experiments and reporting practices, potentially including proteomics-specific detection biases.
- **Sequence similarity:** Protein clustering and unseen-window evaluation reduce certain forms of overlap but do not eliminate all sequence dependencies.
- **Protein context:** ESM-2 received at most 64 amino acids rather than complete protein sequences.
- **Biochemical interpretation:** Predictive associations with surrounding residues do not establish direct mechanistic effects on trypsin cleavage.
- **Generalizability:** The present study focuses on a single protease and the available MEROPS substrate records.

## 7. Tools and Technologies

- **Programming and data analysis:** Python, NumPy, pandas, SQL
- **Machine learning:** scikit-learn, PyTorch
- **Protein language models:** Hugging Face Transformers, ESM-2
- **Sequence processing:** Biopython
- **Sequence clustering:** MMseqs2
- **Database:** MySQL
- **Visualization:** Matplotlib
- **Development environment:** JupyterLab

## 8. Repository Organization

The project is organized into notebooks corresponding to the main stages of the analysis.

| Notebook | Description |
|---|---|
| `01_preprocessing.ipynb` | MEROPS extraction, coordinate validation, and sequence preprocessing |
| `02_dataset_preparation.ipynb` | Candidate-site generation and cluster-aware dataset splitting |
| `03_baseline_models.ipynb` | Biochemical baseline, logistic regression, and positional analyses |
| `04_neural_network.ipynb` | PyTorch MLP experiments and architecture comparison |
| `05_esm2_embeddings.ipynb` | ESM-2 embedding extraction for short and extended contexts |
| `06_esm2_classifier.ipynb` | Classification using pretrained embeddings and extended one-hot contexts |
| `07_final_evaluation.ipynb` | Held-out model comparison, robustness analysis, and confidence intervals |

The repository also contains SQL queries and saved experiment results.

Raw MEROPS downloads, intermediate datasets, large embedding arrays, local environments, and trained model checkpoints are excluded from version control.

## 9. Reproducibility

The analysis workflow consists of:

1. Obtain the relevant MEROPS database records and import them into a local MySQL database.
2. Run the SQL queries and preprocessing notebook to reconstruct candidate cleavage sites.
3. Cluster substrate sequences with MMseqs2 and generate train/validation/test assignments.
4. Train the sequence-based baseline models.
5. Generate ESM-2 embeddings using the specified pretrained checkpoint.
6. Train the embedding-based classifiers.
7. Run the final held-out evaluation and generate figures.

Reproducing the full workflow requires access to the underlying MEROPS data and appropriate Python, MySQL, and MMseqs2 installations.

## 10. Conclusion

DigestLM demonstrates that **increasing local sequence context can provide substantial predictive benefits for identifying reported trypsin cleavage-site annotations**.

Among the approaches investigated, 64-aa one-hot logistic regression achieved the highest observed performance on held-out protein clusters, outperforming both the small neural network and the tested frozen ESM-2 representation.

The results highlight the value of carefully curated biological datasets, sequence-aware evaluation strategies, and strong conventional baselines when assessing machine-learning methods for computational biology.

Future extensions could investigate complete protein context, alternative pretrained representations, additional proteases, and datasets containing experimentally confirmed non-cleavage sites.
