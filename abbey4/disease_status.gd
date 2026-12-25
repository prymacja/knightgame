extends RefCounted

## Disease is currently an acquired, saved flag. No periodic damage,
## recovery penalty, treatment, immunity or visual actor tint is implied
## until those gameplay rules are explicitly introduced.
static func restored(value:Variant)->bool:
	return value is bool and value
