% Let's start with an example predicted mask.
% In your actual code, this would come from:
% L_pred_categorical = semanticseg(testImage, net);
% predictedMask = L_pred_categorical == "wound";

% For demonstration, let's create a sample mask
[columnsInImage, rowsInImage] = meshgrid(1:512, 1:512);
circlePixels = (rowsInImage - 256).^2 + (columnsInImage - 256).^2 <= 150^2;
predictedMask = circlePixels;

%% Step 1: Clean Up the Mask
% It's good practice to ensure you have one single, solid object.
% Remove small noise/islands (objects smaller than 50 pixels)
cleanedMask = bwareaopen(predictedMask, 50);
% Fill any holes inside the main wound area
filledMask = imfill(cleanedMask, 'holes');

figure;
imshow(filledMask);
title('Cleaned and Filled Wound Mask');

%% Step 2: Extract the Boundary
% Find the exterior boundary of the wound region.
% The 'noholes' option is fastest.
boundaries = bwboundaries(filledMask, 'noholes');
% bwboundaries can find multiple objects; we'll assume the largest is the wound.
woundBoundary = boundaries{1}; % Get the pixel coordinates (row, col)

hold on;
plot(woundBoundary(:,2), woundBoundary(:,1), 'g', 'LineWidth', 2);
title('Mask with Extracted Boundary');
hold off;

%% Step 3: Simplify the Path
% The boundary has too many points. Let's downsample it by taking every Nth point.
% A simplification factor of 20 is a good starting point.
simplificationFactor = 20;
simpleBoundary = woundBoundary(1:simplificationFactor:end, :);

figure;
imshow(filledMask);
hold on;
plot(simpleBoundary(:,2), simpleBoundary(:,1), 'r.-', 'MarkerSize', 15, 'LineWidth', 2);
title('Simplified Path for Robot');
hold off;

%% Step 4: CALIBRATE - Convert Pixels to Millimeters (CRITICAL STEP)
% You MUST determine this calibration yourself.
% How many millimeters does one pixel represent in your image?
% This depends on your camera, lens, and distance to the subject.

% --- EXAMPLE CALIBRATION VALUES (YOU MUST CHANGE THESE!) ---
mm_per_pixel = 0.25; % e.g., You measured a 10mm object that was 40 pixels long (10/40 = 0.25)
origin_offset_mm = [50, 50]; % The [X, Y] position of the image's top-left corner (pixel 1,1) in the robot's coordinate system.

% Convert pixel coordinates (row, col) to robot coordinates (X, Y)
% NOTE: Image 'col' is robot 'X', and image 'row' is robot 'Y'.
% We might need to flip an axis depending on the robot setup.
robot_path_mm = zeros(size(simpleBoundary, 1), 2);
for i = 1:size(simpleBoundary, 1)
    pixel_row = simpleBoundary(i, 1);
    pixel_col = simpleBoundary(i, 2);
    
    % Conversion logic
    robot_x = (pixel_col * mm_per_pixel) + origin_offset_mm(1);
    robot_y = (pixel_row * mm_per_pixel) + origin_offset_mm(2); % May need to be negative if Y-axis is flipped
    
    robot_path_mm(i, :) = [robot_x, robot_y];
end

%% Step 5: Generate the G-code File
% Define some robot parameters
safe_Z_height = 5.0;      % Safe height for rapid travel moves (in mm)
work_Z_height = 0.5;      % Height for the actual work/scan (in mm)
feed_rate = 1500;         % Movement speed in mm/minute

% Open a file for writing
gcode_filename = 'wound_trajectory.gcode';
fileID = fopen(gcode_filename, 'w');

% --- Write Header ---
fprintf(fileID, 'G21 ; Set units to millimeters\n');
fprintf(fileID, 'G90 ; Use absolute positioning\n');
fprintf(fileID, 'G1 F%d ; Set the feed rate\n\n', feed_rate);

% --- Write Trajectory ---
% 1. Go to a safe height
fprintf(fileID, 'G0 Z%.2f ; Lift tool to safe height\n', safe_Z_height);

% 2. Move to the starting point of the boundary
start_point = robot_path_mm(1, :);
fprintf(fileID, 'G0 X%.2f Y%.2f ; Rapid move to start of boundary\n', start_point(1), start_point(2));

% 3. Lower the tool to the working height
fprintf(fileID, 'G1 Z%.2f ; Lower tool to working height\n\n', work_Z_height);

% 4. Trace the boundary
disp('Generating G-code...');
for i = 2:size(robot_path_mm, 1)
    next_point = robot_path_mm(i, :);
    fprintf(fileID, 'G1 X%.2f Y%.2f\n', next_point(1), next_point(2));
end
% Close the loop by returning to the first point
fprintf(fileID, 'G1 X%.2f Y%.2f ; Close the loop\n\n', start_point(1), start_point(2));

% --- Write Footer ---
% 5. Lift the tool
fprintf(fileID, 'G0 Z%.2f ; Lift tool back to safe height\n', safe_Z_height);

% 6. Return to home position (optional)
fprintf(fileID, 'G0 X0 Y0 ; Return to home\n');

% 7. End of program
fprintf(fileID, 'M2 ; End of program\n');

% Close the file
fclose(fileID);
disp(['G-code saved to: ', gcode_filename]);