set -e

# The script must be launched from it's directory.
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
cd "$script_dir"

# Workflow parameters.
homol_archive='input_data/Homol-SG-All.zip'
ori_archive='input_data/Ori-Campari_Refined-SuperGlue.zip'

# Extract the MicMac-v1 tie points and initial orientations.
unzip -oq "$homol_archive" -d .
unzip -oq "$ori_archive" -d .

# Define the satellite, aerial, and complete image sets.
MMVII EditSet Satellite.xml = 'Crop.*tif'
MMVII EditSet Aerial.xml = 'OIS-Reech_.*tif'
MMVII EditSet AllIm.xml = '.*tif'

# Import the MicMac-v1 tie points and aerial orientations.
MMVII TiePConvert AllIm.xml MMV1 tiePts V1Ext="-SG-All" Post=dat
MMVII V1OriConv Ori-Campari_Refined-SuperGlue/ V1Conik

# Import the satellite orientations from their corresponding XML files.
MMVII ImportInitExtSens Satellite.xml '[([A-z]{4})-(.*).tif,Ori-Campari_Refined-SuperGlue/UnCorExtern-Orientation-eTIGB_MMDimap2-$1-UnCorExtern-Orientation-eTIGB_MMDimap2-$2.XML.xml.xml]' V1Sat

# Create a local RTL coordinate system and convert both sensor groups to it.
MMVII SysCoCreateRTL Satellite.xml RTL Z0=0 InOri=V1Sat
MMVII OriChSysCo Satellite.xml RTL V1Sat SatRTL
MMVII OriChSysCo Aerial.xml RTL V1Conik AllRTL SysIn=L93
MMVII OriParametrizeSensor Satellite.xml SatRTL AllRTL 0

# Generate reference coordinates and image measurements for the block.
MMVII TestSensor Aerial.xml AllRTL OutObjCoordWorld=Conik-RTLRef OutObjMesInstr=Conik-RTLRef SzGen=[7,3] NbProc=1
MMVII TestSensor Satellite.xml AllRTL OutObjCoordWorld=Sat-RTLRef OutObjMesInstr=Sat-RTLRef SzGen=[7,3] NbProc=1
MMVII TestSensor AllIm.xml AllRTL OutObjCoordWorld=AllRTLRef OutObjMesInstr=AllRTLRef SzGen=[7,3] NbProc=1

# Adjust the block using the aerial reference observations and tie points.
MMVII OriBundleAdj AllIm.xml AllRTL AdjRTL_Conik GCP2D=[[Conik-RTLRef,1]] GCP3D=[[Conik-RTLRef,0]] TPDir=tiePts TiePWeight=[0.1,0.5]

# Perturb the satellite sensor and run a second, independent adjustment.
MMVII OriParametrizeSensor Satellite.xml SatRTL AllRTL 0 RandomPerturb=0.001
MMVII OriBundleAdj AllIm.xml AllRTL AdjRTL GCP2D=[[AllRTLRef,1]] GCP3D=[[AllRTLRef,0]] TPDir=tiePts TiePWeight=[0.1,0.5]

# Visualize the result in 3D.
MMVII VisuPose3D AllIm.xml AdjRTL InMulTieP=tiePts