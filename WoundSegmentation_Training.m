% 1. Create Datastores
clear all
close all
clc
dataDir = 'C:\Users\diani\OneDrive\Documentos\DCC\wound-segmentation-master\wound-segmentation-master\data';
imagePaths_FUSC = {
    fullfile(dataDir, 'Foot Ulcer Segmentation Challenge', 'train', 'images'),
    fullfile(dataDir, 'Foot Ulcer Segmentation Challenge', 'validation', 'images')
};
labelPaths_FUSC = {
    fullfile(dataDir, 'Foot Ulcer Segmentation Challenge', 'train', 'labels'),
    fullfile(dataDir, 'Foot Ulcer Segmentation Challenge', 'validation', 'labels')
};
allImagePaths = [imagePaths_FUSC];
allLabelPaths = [labelPaths_FUSC];
disp("Rutas de datos configuradas correctamente.");
% Create image datastore
imds = imageDatastore(allImagePaths, 'FileExtensions', '.png', 'IncludeSubfolders', true);
% Define the class names and their corresponding pixel values
classNames = ["background", "wound"];
labelIDs = uint8([0, 255]); % Convert labelIDs to uint8 to match the image data
% Create pixel label datastore with a custom read function
% The custom function ensures the image is read as a 2D grayscale array
pxds = pixelLabelDatastore(allLabelPaths, classNames, labelIDs, ...
    'FileExtensions', '.png', ...
    'IncludeSubfolders', true, ...
    'ReadFcn', @(filename) rgb2gray(imread(filename, 'png'))); % ⚠️ Corrección clave aquí
disp("Image and pixel label datastores created successfully.");
% Combine and Verify
ds = combine(imds, pxds);
disp("Datastores combined successfully, ready for training.");

% --- VERIFICACIÓN OPCIONAL ---
% Lee un par de ejemplos del datastore para verificar la conversión
disp("Verificando la lectura de los datastores...");
data = read(ds);

% Extrae la imagen y la etiqueta
I = data{1,1};
L_categorical = data{1,2};

% Visualiza el resultado
figure;
montage({I, labeloverlay(I, L_categorical)});
title('Single Image and Labeled Wound (Verification)');

% Cierra la figura de prueba
pause(2); % Pausa para que puedas ver el resultado
close all;
disp("Verificación completada. El datastore funciona correctamente.");

% Define the class names and their corresponding pixel values
classNames = ["background", "wound"];
labelIDs = uint8([0, 255]); 

% Create pixel label datastore with a custom read function
pxds = pixelLabelDatastore(allLabelPaths, classNames, labelIDs, ...
    'FileExtensions', '.png', ...
    'IncludeSubfolders', true, ...
    'ReadFcn', @(filename) rgb2gray(imread(filename, 'png')));

% --- Corrected Data Splitting Logic ---
% Get all file paths from the datastores
allImageFilePaths = imds.Files;
allLabelFilePaths = pxds.Files;

% Get the number of images
numImages = numel(allImageFilePaths);

% Manually split the file paths
rng(0); % For reproducibility
idx = randperm(numImages);
splitIdx = floor(numImages * 0.8); % 80% for training
trainIdx = idx(1:splitIdx);
valIdx = idx(splitIdx+1:end);

% Split the file paths into training and validation sets
imdsTrainPaths = allImageFilePaths(trainIdx);
imdsValPaths = allImageFilePaths(valIdx);
pxdsTrainPaths = allLabelFilePaths(trainIdx);
pxdsValPaths = allLabelFilePaths(valIdx);

% Create new datastores from the split paths
imdsTrain = imageDatastore(imdsTrainPaths);
imdsVal = imageDatastore(imdsValPaths);
pxdsTrain = pixelLabelDatastore(pxdsTrainPaths, classNames, labelIDs, 'ReadFcn', @(filename) rgb2gray(imread(filename, 'png')));
pxdsVal = pixelLabelDatastore(pxdsValPaths, classNames, labelIDs, 'ReadFcn', @(filename) rgb2gray(imread(filename, 'png')));

% Combine the training and validation datastores
dsTrain = combine(imdsTrain, pxdsTrain);
dsVal = combine(imdsVal, pxdsVal);

disp("Full dataset split into training and validation sets successfully.");
disp("Training set size: " + numel(imdsTrain.Files) + " images");
disp("Validation set size: " + numel(imdsVal.Files) + " images");

% Define the input size of the images (height, width, number of channels)
% Your mages are 512x512 pixels with 3 color channels (RGB)
inputSize = [512 512 3];

% Define the number of classes: 'background' and 'wound'
numClasses = 2; 

% Use the 'unetLayers' function to create the U-Net architecture
% This function generates a complete U-Net for you.
lgraph = unetLayers(inputSize, numClasses);

disp("U-Net architecture defined.");

% Set the training options
options = trainingOptions('adam', ...            % Use the Adam optimizer
    'InitialLearnRate', 1e-4, ...               % Set a small initial learning rate
    'MaxEpochs', 50, ...                        % Train for 50 epochs
    'MiniBatchSize', 16, ...                    % Process 16 images at a time
    'Plots', 'training-progress', ...           % Display a live plot of training progress
    'ValidationData', dsVal, ...                % Use the validation datastore to monitor performance
    'ValidationFrequency', 20, ...              % Validate the model every 20 iterations
    'Verbose', false);                          % Do not display the console output

% Start training the network
[net, info] = trainNetwork(dsTrain, lgraph, options);

disp("Training complete.");

save('WoundSegmentation_UNet.mat', 'net');