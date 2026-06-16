// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'editor.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$EditOperation {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EditOperation);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'EditOperation()';
}


}

/// @nodoc
class $EditOperationCopyWith<$Res>  {
$EditOperationCopyWith(EditOperation _, $Res Function(EditOperation) __);
}


/// Adds pattern-matching-related methods to [EditOperation].
extension EditOperationPatterns on EditOperation {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( EditOperation_Crop value)?  crop,TResult Function( EditOperation_Resize value)?  resize,TResult Function( EditOperation_Rotate value)?  rotate,TResult Function( EditOperation_Straighten value)?  straighten,TResult Function( EditOperation_Flip value)?  flip,required TResult orElse(),}){
final _that = this;
switch (_that) {
case EditOperation_Crop() when crop != null:
return crop(_that);case EditOperation_Resize() when resize != null:
return resize(_that);case EditOperation_Rotate() when rotate != null:
return rotate(_that);case EditOperation_Straighten() when straighten != null:
return straighten(_that);case EditOperation_Flip() when flip != null:
return flip(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( EditOperation_Crop value)  crop,required TResult Function( EditOperation_Resize value)  resize,required TResult Function( EditOperation_Rotate value)  rotate,required TResult Function( EditOperation_Straighten value)  straighten,required TResult Function( EditOperation_Flip value)  flip,}){
final _that = this;
switch (_that) {
case EditOperation_Crop():
return crop(_that);case EditOperation_Resize():
return resize(_that);case EditOperation_Rotate():
return rotate(_that);case EditOperation_Straighten():
return straighten(_that);case EditOperation_Flip():
return flip(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( EditOperation_Crop value)?  crop,TResult? Function( EditOperation_Resize value)?  resize,TResult? Function( EditOperation_Rotate value)?  rotate,TResult? Function( EditOperation_Straighten value)?  straighten,TResult? Function( EditOperation_Flip value)?  flip,}){
final _that = this;
switch (_that) {
case EditOperation_Crop() when crop != null:
return crop(_that);case EditOperation_Resize() when resize != null:
return resize(_that);case EditOperation_Rotate() when rotate != null:
return rotate(_that);case EditOperation_Straighten() when straighten != null:
return straighten(_that);case EditOperation_Flip() when flip != null:
return flip(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( int x,  int y,  int width,  int height)?  crop,TResult Function( int width,  int height)?  resize,TResult Function( int degrees)?  rotate,TResult Function( double degrees)?  straighten,TResult Function( bool horizontal,  bool vertical)?  flip,required TResult orElse(),}) {final _that = this;
switch (_that) {
case EditOperation_Crop() when crop != null:
return crop(_that.x,_that.y,_that.width,_that.height);case EditOperation_Resize() when resize != null:
return resize(_that.width,_that.height);case EditOperation_Rotate() when rotate != null:
return rotate(_that.degrees);case EditOperation_Straighten() when straighten != null:
return straighten(_that.degrees);case EditOperation_Flip() when flip != null:
return flip(_that.horizontal,_that.vertical);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( int x,  int y,  int width,  int height)  crop,required TResult Function( int width,  int height)  resize,required TResult Function( int degrees)  rotate,required TResult Function( double degrees)  straighten,required TResult Function( bool horizontal,  bool vertical)  flip,}) {final _that = this;
switch (_that) {
case EditOperation_Crop():
return crop(_that.x,_that.y,_that.width,_that.height);case EditOperation_Resize():
return resize(_that.width,_that.height);case EditOperation_Rotate():
return rotate(_that.degrees);case EditOperation_Straighten():
return straighten(_that.degrees);case EditOperation_Flip():
return flip(_that.horizontal,_that.vertical);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( int x,  int y,  int width,  int height)?  crop,TResult? Function( int width,  int height)?  resize,TResult? Function( int degrees)?  rotate,TResult? Function( double degrees)?  straighten,TResult? Function( bool horizontal,  bool vertical)?  flip,}) {final _that = this;
switch (_that) {
case EditOperation_Crop() when crop != null:
return crop(_that.x,_that.y,_that.width,_that.height);case EditOperation_Resize() when resize != null:
return resize(_that.width,_that.height);case EditOperation_Rotate() when rotate != null:
return rotate(_that.degrees);case EditOperation_Straighten() when straighten != null:
return straighten(_that.degrees);case EditOperation_Flip() when flip != null:
return flip(_that.horizontal,_that.vertical);case _:
  return null;

}
}

}

/// @nodoc


class EditOperation_Crop extends EditOperation {
  const EditOperation_Crop({required this.x, required this.y, required this.width, required this.height}): super._();
  

 final  int x;
 final  int y;
 final  int width;
 final  int height;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EditOperation_CropCopyWith<EditOperation_Crop> get copyWith => _$EditOperation_CropCopyWithImpl<EditOperation_Crop>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EditOperation_Crop&&(identical(other.x, x) || other.x == x)&&(identical(other.y, y) || other.y == y)&&(identical(other.width, width) || other.width == width)&&(identical(other.height, height) || other.height == height));
}


@override
int get hashCode => Object.hash(runtimeType,x,y,width,height);

@override
String toString() {
  return 'EditOperation.crop(x: $x, y: $y, width: $width, height: $height)';
}


}

/// @nodoc
abstract mixin class $EditOperation_CropCopyWith<$Res> implements $EditOperationCopyWith<$Res> {
  factory $EditOperation_CropCopyWith(EditOperation_Crop value, $Res Function(EditOperation_Crop) _then) = _$EditOperation_CropCopyWithImpl;
@useResult
$Res call({
 int x, int y, int width, int height
});




}
/// @nodoc
class _$EditOperation_CropCopyWithImpl<$Res>
    implements $EditOperation_CropCopyWith<$Res> {
  _$EditOperation_CropCopyWithImpl(this._self, this._then);

  final EditOperation_Crop _self;
  final $Res Function(EditOperation_Crop) _then;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? x = null,Object? y = null,Object? width = null,Object? height = null,}) {
  return _then(EditOperation_Crop(
x: null == x ? _self.x : x // ignore: cast_nullable_to_non_nullable
as int,y: null == y ? _self.y : y // ignore: cast_nullable_to_non_nullable
as int,width: null == width ? _self.width : width // ignore: cast_nullable_to_non_nullable
as int,height: null == height ? _self.height : height // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class EditOperation_Resize extends EditOperation {
  const EditOperation_Resize({required this.width, required this.height}): super._();
  

 final  int width;
 final  int height;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EditOperation_ResizeCopyWith<EditOperation_Resize> get copyWith => _$EditOperation_ResizeCopyWithImpl<EditOperation_Resize>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EditOperation_Resize&&(identical(other.width, width) || other.width == width)&&(identical(other.height, height) || other.height == height));
}


@override
int get hashCode => Object.hash(runtimeType,width,height);

@override
String toString() {
  return 'EditOperation.resize(width: $width, height: $height)';
}


}

/// @nodoc
abstract mixin class $EditOperation_ResizeCopyWith<$Res> implements $EditOperationCopyWith<$Res> {
  factory $EditOperation_ResizeCopyWith(EditOperation_Resize value, $Res Function(EditOperation_Resize) _then) = _$EditOperation_ResizeCopyWithImpl;
@useResult
$Res call({
 int width, int height
});




}
/// @nodoc
class _$EditOperation_ResizeCopyWithImpl<$Res>
    implements $EditOperation_ResizeCopyWith<$Res> {
  _$EditOperation_ResizeCopyWithImpl(this._self, this._then);

  final EditOperation_Resize _self;
  final $Res Function(EditOperation_Resize) _then;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? width = null,Object? height = null,}) {
  return _then(EditOperation_Resize(
width: null == width ? _self.width : width // ignore: cast_nullable_to_non_nullable
as int,height: null == height ? _self.height : height // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class EditOperation_Rotate extends EditOperation {
  const EditOperation_Rotate({required this.degrees}): super._();
  

 final  int degrees;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EditOperation_RotateCopyWith<EditOperation_Rotate> get copyWith => _$EditOperation_RotateCopyWithImpl<EditOperation_Rotate>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EditOperation_Rotate&&(identical(other.degrees, degrees) || other.degrees == degrees));
}


@override
int get hashCode => Object.hash(runtimeType,degrees);

@override
String toString() {
  return 'EditOperation.rotate(degrees: $degrees)';
}


}

/// @nodoc
abstract mixin class $EditOperation_RotateCopyWith<$Res> implements $EditOperationCopyWith<$Res> {
  factory $EditOperation_RotateCopyWith(EditOperation_Rotate value, $Res Function(EditOperation_Rotate) _then) = _$EditOperation_RotateCopyWithImpl;
@useResult
$Res call({
 int degrees
});




}
/// @nodoc
class _$EditOperation_RotateCopyWithImpl<$Res>
    implements $EditOperation_RotateCopyWith<$Res> {
  _$EditOperation_RotateCopyWithImpl(this._self, this._then);

  final EditOperation_Rotate _self;
  final $Res Function(EditOperation_Rotate) _then;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? degrees = null,}) {
  return _then(EditOperation_Rotate(
degrees: null == degrees ? _self.degrees : degrees // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class EditOperation_Straighten extends EditOperation {
  const EditOperation_Straighten({required this.degrees}): super._();
  

 final  double degrees;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EditOperation_StraightenCopyWith<EditOperation_Straighten> get copyWith => _$EditOperation_StraightenCopyWithImpl<EditOperation_Straighten>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EditOperation_Straighten&&(identical(other.degrees, degrees) || other.degrees == degrees));
}


@override
int get hashCode => Object.hash(runtimeType,degrees);

@override
String toString() {
  return 'EditOperation.straighten(degrees: $degrees)';
}


}

/// @nodoc
abstract mixin class $EditOperation_StraightenCopyWith<$Res> implements $EditOperationCopyWith<$Res> {
  factory $EditOperation_StraightenCopyWith(EditOperation_Straighten value, $Res Function(EditOperation_Straighten) _then) = _$EditOperation_StraightenCopyWithImpl;
@useResult
$Res call({
 double degrees
});




}
/// @nodoc
class _$EditOperation_StraightenCopyWithImpl<$Res>
    implements $EditOperation_StraightenCopyWith<$Res> {
  _$EditOperation_StraightenCopyWithImpl(this._self, this._then);

  final EditOperation_Straighten _self;
  final $Res Function(EditOperation_Straighten) _then;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? degrees = null,}) {
  return _then(EditOperation_Straighten(
degrees: null == degrees ? _self.degrees : degrees // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc


class EditOperation_Flip extends EditOperation {
  const EditOperation_Flip({required this.horizontal, required this.vertical}): super._();
  

 final  bool horizontal;
 final  bool vertical;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EditOperation_FlipCopyWith<EditOperation_Flip> get copyWith => _$EditOperation_FlipCopyWithImpl<EditOperation_Flip>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EditOperation_Flip&&(identical(other.horizontal, horizontal) || other.horizontal == horizontal)&&(identical(other.vertical, vertical) || other.vertical == vertical));
}


@override
int get hashCode => Object.hash(runtimeType,horizontal,vertical);

@override
String toString() {
  return 'EditOperation.flip(horizontal: $horizontal, vertical: $vertical)';
}


}

/// @nodoc
abstract mixin class $EditOperation_FlipCopyWith<$Res> implements $EditOperationCopyWith<$Res> {
  factory $EditOperation_FlipCopyWith(EditOperation_Flip value, $Res Function(EditOperation_Flip) _then) = _$EditOperation_FlipCopyWithImpl;
@useResult
$Res call({
 bool horizontal, bool vertical
});




}
/// @nodoc
class _$EditOperation_FlipCopyWithImpl<$Res>
    implements $EditOperation_FlipCopyWith<$Res> {
  _$EditOperation_FlipCopyWithImpl(this._self, this._then);

  final EditOperation_Flip _self;
  final $Res Function(EditOperation_Flip) _then;

/// Create a copy of EditOperation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? horizontal = null,Object? vertical = null,}) {
  return _then(EditOperation_Flip(
horizontal: null == horizontal ? _self.horizontal : horizontal // ignore: cast_nullable_to_non_nullable
as bool,vertical: null == vertical ? _self.vertical : vertical // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
