# CALIBER Analysis Environment Setup

This document explains how to set up the Python + R environment for CALIBER data analysis.

## Quick Start (Recommended)

### Option 1: Using Conda (Easiest)

1. **Create the environment from the YAML file:**
   ```bash
   cd "/Users/olga/Olga's workspace/Everyone.AI/Caliber/Data Analysis"
   conda env create -f environment.yml
   ```

2. **Activate the environment:**
   ```bash
   conda activate caliber_analysis
   ```

3. **Register the Jupyter kernel:**
   ```bash
   python -m ipykernel install --user --name=caliber_analysis --display-name="CALIBER Analysis"
   ```

4. **Launch Jupyter:**
   ```bash
   jupyter lab
   ```

5. **Select the kernel:**
   - In Jupyter, select "CALIBER Analysis" from the kernel menu

### Option 2: Using pip + System R

If you prefer to use system R:

1. **Install R packages** (in R console or RStudio):
   ```r
   install.packages(c("irr", "dplyr", "tidyr", "ggplot2"), 
                    repos="https://cloud.r-project.org")
   ```

2. **Create Python virtual environment:**
   ```bash
   cd "/Users/olga/Olga's workspace/Everyone.AI/Caliber/Data Analysis"
   python -m venv venv_caliber
   source venv_caliber/bin/activate  # On Windows: venv_caliber\Scripts\activate
   ```

3. **Install Python packages:**
   ```bash
   pip install -r requirements.txt
   ```

4. **Configure rpy2 to find your R installation:**
   ```bash
   # Find R location
   which R
   
   # Set environment variable (add to ~/.bashrc or ~/.zshrc for persistence)
   export R_HOME=/Library/Frameworks/R.framework/Resources  # Adjust path as needed
   ```

5. **Register Jupyter kernel:**
   ```bash
   python -m ipykernel install --user --name=caliber_analysis --display-name="CALIBER Analysis"
   ```

## Dependencies

### Python Packages
- **pandas**: Data manipulation and CSV handling
- **numpy**: Numerical operations
- **jupyterlab**: Jupyter notebook interface
- **ipykernel**: Jupyter kernel support
- **rpy2**: Python-R interface for running R code in notebooks

### R Packages
- **irr**: Inter-rater reliability (Cohen's kappa, Krippendorff's alpha)
- **dplyr**: Data manipulation (filter, select, mutate, etc.)
- **tidyr**: Data tidying (pivot_wider, pivot_longer)
- **ggplot2**: Data visualization (plots and heatmaps)

## Troubleshooting

### Issue: "Library not loaded: libRblas.dylib" (macOS)

This means rpy2 can't find your R installation.

**Fix:**
```bash
# Find your R installation
R RHOME

# Set R_HOME environment variable
export R_HOME=$(R RHOME)

# Reinstall rpy2
pip uninstall rpy2
pip install rpy2
```

### Issue: "impossible de trouver la fonction 'ggplot'" 

This means ggplot2 is installed but not loaded in the R session. The fix is already included in the notebook (Cell 2 loads it), but if you see this error, make sure Cell 2 includes:

```r
library(ggplot2)
```

### Issue: Kernel crashes when running R cells

1. **Check R installation:**
   ```bash
   which R
   R --version
   ```

2. **Verify rpy2 can find R:**
   ```python
   import rpy2.robjects as ro
   print(ro.r('R.version.string'))
   ```

3. **Reinstall with matching versions:**
   - Use conda (Option 1) to ensure compatible versions

## Verifying Installation

Run this in a Python notebook cell to verify everything works:

```python
# Test Python packages
import pandas as pd
import numpy as np
print("✓ Python packages loaded")

# Test R integration
%load_ext rpy2.ipython
print("✓ rpy2 loaded")
```

Then in an R cell:
```r
%%R
library(irr); library(dplyr); library(tidyr); library(ggplot2)
cat("✓ All R packages loaded successfully\n")
cat("R version:", R.version.string, "\n")
```

## Updating the Environment

To add new packages:

**Python:**
```bash
conda activate caliber_analysis
pip install <package_name>
# or
conda install <package_name>
```

**R:**
```r
%%R
install.packages("<package_name>", repos="https://cloud.r-project.org")
```

## Notes

- The environment uses Python 3.12 and R 4.4 (latest stable versions as of 2026)
- rpy2 allows seamless R code execution within Jupyter notebooks using `%%R` magic
- All file paths use Python's pathlib for cross-platform compatibility
- R packages are loaded at the start of the analysis notebook (Cell 2)
