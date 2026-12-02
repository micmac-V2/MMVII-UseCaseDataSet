# clear everything
rm -rf MMVII-PhgrProj/

# download scan files
if [ ! -f LE03.e57 ]; then
    wget https://zenodo.org/records/23017422/files/LE03.e57
fi
if [ ! -f LE04.e57 ]; then
    wget https://zenodo.org/records/23017422/files/LE04.e57
fi

# Import starting points coordinates for survey
MMVII ImportGCP input_data/coord.cor ANXYZSxSySz Init AddInfoFree=0 Comment='*' ChSys=['IGNF:RGF93CC48','RTL*1669720*7293662*0*IGNF:RGF93CC48']

# Import the geodetic survey measurements
MMVII ImportOBS input_data/20260703_dh.obs Survey

# Compute geodetic survey
MMVII OriBundleAdj NONE NONE NONE TopoDirIn=Survey GCP3D=[[Init,1,SurveyGCPs]]

# import tie points
mkdir -p MMVII-PhgrProj/MulTieP/TPv1/
unzip input_data/TPv1.zip -d MMVII-PhgrProj/MulTieP/TPv1/

# Create a default calibration
MMVII OriCreateCalib 'FG0A040[5678].JPG' Calib Proj=FE_EquiDist

# Compute relative poses
MMVII OriPoseEstimRelGlob 'FG0A040[5678].*.JPG' Rel Calib  InMulTieP=TPv1
MMVII OriPoseEstimGlobHierarchical "FG0A040[5678].*.JPG" Rel Calib Rel

# Compensate to improve calibration
MMVII OriBundleAdj "FG0A040[5678].*.JPG" Rel RelAdj AddTieP=[TPv1,1,1,100]

# Extract targets on images
MMVII CodedTargetCheckBoardExtract ".*.JPG" input_data/IGNIndoor_Nbb14_Freq2_Hamm3_Run4_4_SpecEncoding_FullSpecif.xml StrV=J

# Bascule on GCPs from survey, gets stats and visualization
MMVII GCPAbsOri "FG0A040[5678].*.JPG" RelAdj Std SurveyGCPs Init
MMVII ReportGCP "FG0A0(2.|3.|4[0-4]).*.JPG" SurveyGCPs Std Init
MMVII VisuPose3D "FG0A0(2.|3.|4[0-4]).*.JPG" Init InMulTieP=TPv1 CamScale=0.03

# Import TLS scans
MMVII ImportTLS LE03.e57 LE03 a
MMVII ImportTLS LE04.e57 LE04 a

# Extract coded targets
MMVII CodedTargetCheckBoardExtract "LE..-a.tsl.gif" input_data/IGNIndoor_Nbb14_Freq2_Hamm3_Run4_4_SpecEncoding_FullSpecif.xml StrV='J' ModeDist=PlaneEstim

# Initialize TLS poses with GCPs
MMVII InitTLS LE03-a.tsl.gif Init GCP3D=SurveyGCPs GCP2D=Std
MMVII InitTLS LE04-a.tsl.gif Init GCP3D=SurveyGCPs GCP2D=Std

# Make scan co-registration
MMVII OriBundleAdj '.*.tsl.gif' Init AdjScans LidarLidar=['.*',1,0.10,0.002,10,[Lin,[3]],[Lin,[2]]] PatFzOrient='LE03.*' PatFzCenters='LE03.*'
MMVII VisuPose3D '.*.tsl.gif'  AdjScans TLScloudDezoom=6 CamScale=0.03

# Make an adjustment with scan co-registration, photo tie points, tie points projected on scans, GCP observations and survey measurements
MMVII OriBundleAdj '.*(.JPG|.gif)' Init AdjMix TopoDirIn=Survey AddTieP=[TPv1,1,1,100] LidarLidar=['.*',1,0.10,0.002,10,[Lin,[3]],[Lin,[2]]]  GCP2D=[Std,1] GCP3D=[SurveyGCPs,1] TLSPhotoTieP=[1,0.002,0.002,[Lin,[3]]] 
MMVII ReportPoseCmp ".*(.JPG|.gif)" Init AdjMix Verbose=1

# Make an adjustment with only photometric constraints between TLS and photo (no GCP, thus fix 1 scan)
MMVII OriBundleAdj '.*(.JPG|.gif)' Init AdjPhotometry LidarPhoto=[Correl,'.*',1] PatFzOrient='LE03.*' PatFzCenters='LE03.*' PPFzCal='.*' Cond=1 UC_UK=[]

# Make an adjustment with tie points (no GCP, thus fix 1 scan)
MMVII OriBundleAdj '.*(.JPG|.gif)' Init AdjTieP AddTieP=[TPv1,1,1,100] LidarLidar=['.*',1,0.10,0.002,10,[Lin,[3]],[Lin,[2]]] TLSPhotoTieP=[1,0.002,0.002,[Lin,[3]]] PatFzOrient='LE03.*' PatFzCenters='LE03.*' PPFzCal='.*' Cond=1 UC_UK=[]
MMVII ReportPoseCmp '.*(.JPG|.gif)' AdjPhotometry AdjTieP Verbose=1

# Compare the adjustments on GCP residuals
MMVII ReportGCP '.*(.JPG|.gif)' SurveyGCPs Std AdjPhotometry
MMVII ReportGCP '.*(.JPG|.gif)' SurveyGCPs Std AdjTieP

