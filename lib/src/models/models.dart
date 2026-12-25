export './predictions/prediction.dart';
export './predictions/fetched_prediction.dart';
export './predictions/sub_models/metrics.dart';
export './predictions/stream_event.dart';
export './model/model.dart';
export './model/version.dart';
export './collection/collection.dart';
export './paginated.dart';
export '../utils/enum.dart';

import './predictions/prediction.dart';
import './paginated.dart';
import './model/version.dart';

typedef PaginatedPredictions = ReplicatePage<Prediction>;
typedef PaginatedModels = ReplicatePage<ReplicateModelVersion>;
typedef PaginationPrediction = Prediction;
typedef PaginationModel = ReplicateModelVersion;
